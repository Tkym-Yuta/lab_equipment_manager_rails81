require "test_helper"

class PurchaseRequestTest < ActiveSupport::TestCase
  test "5状態を連番で登録する" do
    assert_equal({ "submitted" => 0, "approved" => 1, "rejected" => 2,
                   "purchased" => 3, "canceled" => 4 }, PurchaseRequest.statuses.to_h)
  end

  test "申請は予算未登録でも作成できるが承認不可" do
    request = create_request
    assert request.submitted?
    assert_nil request.budget_id
    assert_not request.approve(amount: 1_000)
    assert_match(/予算が未登録/, request.errors.full_messages.join)
  end

  test "予算不足なら承認できない" do
    create_budget(amount: 999)
    request = create_request
    assert_not request.approve(amount: 1_000)
    assert_match(/予算不足/, request.errors.full_messages.join)
    assert request.reload.submitted?
  end

  test "承認時の参照単価を保存し予算年度にひも付ける" do
    budget = create_budget
    request = create_request
    assert request.approve(amount: 13_000)
    assert request.reload.approved?
    assert_equal budget.id, request.budget_id
    assert_equal 13_000, request.approved_amount
    assert_equal 10_000, request.unit_price_at_approval
    assert request.approved_at.present?
    assert_equal 37_000, budget.remaining_amount
  end

  test "不正な金額形式は承認しない" do
    create_budget
    request = create_request
    ["1.5", "1e3", "-5", "", PurchaseRequest::MAX_AMOUNT + 1].each do |amount|
      assert_not request.approve(amount: amount)
      assert_match(/承認額/, request.errors.full_messages.join)
    end
    assert request.reload.submitted?
  end

  test "予算が既にマイナスなら0円承認も拒否する" do
    budget = create_budget(amount: 10_000)
    first = create_request
    first.approve(amount: 10_000)
    first.confirm_purchase(actual_amount: 15_000, purchased_on: Date.current)
    second = create_request(user: first.user, equipment: first.equipment)
    assert_equal(-5_000, budget.remaining_amount)
    assert_not second.approve(amount: 0)
  end

  test "却下は申請済みだけ" do
    request = create_request
    assert request.reject
    assert request.reload.rejected?
    assert_nil request.budget_id
    assert_not request.reject
  end

  test "承認済みの購入を中止すると確保額が解放される" do
    budget = create_budget
    request = create_request
    request.approve(amount: 10_000)
    assert request.cancel
    assert request.reload.canceled?
    assert_equal 0, budget.reserved_amount
    assert_equal 0, budget.spent_amount
  end

  test "承認額を超えても購入確定でき当初承認額を維持" do
    budget = create_budget(amount: 10_000)
    request = create_request
    request.approve(amount: 10_000)
    result = request.confirm_purchase(actual_amount: 12_000, purchased_on: Date.current)
    assert request.reload.purchased?
    assert_equal 10_000, request.approved_amount
    assert_equal 12_000, request.purchased_equipment.actual_amount
    assert_equal 2_000, result[:approval_overrun_amount]
    assert_equal 2_000, result[:overrun_amount]
    assert_equal(-2_000, budget.remaining_amount)
  end

  test "同じ申請の購入確定を二重に行わない" do
    create_budget
    request = create_request
    request.approve(amount: 10_000)
    request.confirm_purchase(actual_amount: 8_000, purchased_on: Date.current)
    assert_not request.confirm_purchase(actual_amount: 9_000, purchased_on: Date.current)
    assert_equal 1, PurchasedEquipment.where(purchase_request_id: request.id).count
  end

  test "購入日が未来なら拒否して状態を変えない" do
    create_budget
    request = create_request
    request.approve(amount: 10_000)
    assert_not request.confirm_purchase(actual_amount: 3_000, purchased_on: Date.tomorrow)
    assert_match(/購入日/, request.errors.full_messages.join)
    assert request.reload.approved?
  end

  test "不正な購入日なら何も保存せず同じ申請で再試行できる" do
    create_budget
    request = create_request
    assert request.approve(amount: 10_000)
    valid_date = Date.current.iso8601

    ["2025-02-30", "#{valid_date}abc"].each do |invalid_date|
      assert_not request.confirm_purchase(actual_amount: 3_000, purchased_on: invalid_date)
      assert_match(/購入日/, request.errors.full_messages.join)
      assert request.approved?
      assert PurchaseRequest.find(request.id).approved?
      assert_not PurchasedEquipment.exists?(purchase_request_id: request.id)
      assert_nil request.purchased_equipment
    end

    assert request.confirm_purchase(actual_amount: 3_000, purchased_on: valid_date)
    assert request.reload.purchased?
  end

  test "実購入額が小数なら購入記録を作らない" do
    create_budget
    request = create_request
    request.approve(amount: 10_000)

    assert_not request.confirm_purchase(actual_amount: "1.5", purchased_on: Date.current)
    assert_match(/実購入額/, request.errors.full_messages.join)
    assert request.reload.approved?
    assert_nil request.purchased_equipment
  end

  test "状態に応じて承認情報のNULLを検証" do
    request = create_request
    request.status = :approved
    assert_not request.valid?
  end
end
