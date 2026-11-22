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
    assert_raises(PurchaseRequest::BudgetUnavailableError) { request.approve!(amount: 1_000) }
  end

  test "予算不足なら承認できない" do
    create_budget(amount: 999)
    request = create_request
    assert_raises(PurchaseRequest::InsufficientBudgetError) { request.approve!(amount: 1_000) }
    assert request.reload.submitted?
  end

  test "承認時の参照単価を保存し予算年度にひも付ける" do
    budget = create_budget
    request = create_request
    request.approve!(amount: 13_000)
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
    assert_raises(PurchaseRequest::InvalidInputError) { request.approve!(amount: "1.5") }
    assert_raises(PurchaseRequest::InvalidInputError) { request.approve!(amount: "-5") }
  end

  test "予算が既にマイナスなら0円承認も拒否する" do
    budget = create_budget(amount: 10_000)
    first = create_request
    first.approve!(amount: 10_000)
    first.confirm_purchase!(actual_amount: 15_000, purchased_on: Date.current)
    second = create_request(user: first.user, equipment: first.equipment)
    assert_equal(-5_000, budget.remaining_amount)
    assert_raises(PurchaseRequest::InsufficientBudgetError) { second.approve!(amount: 0) }
  end

  test "却下は申請済みだけ" do
    request = create_request
    request.reject!
    assert request.reload.rejected?
    assert_nil request.budget_id
    assert_raises(PurchaseRequest::InvalidTransitionError) { request.reject! }
  end

  test "承認済みの購入を中止すると確保額が解放される" do
    budget = create_budget
    request = create_request
    request.approve!(amount: 10_000)
    request.cancel!
    assert request.reload.canceled?
    assert_equal 0, budget.reserved_amount
    assert_equal 0, budget.spent_amount
  end

  test "承認額を超えても購入確定でき当初承認額を維持" do
    budget = create_budget(amount: 10_000)
    request = create_request
    request.approve!(amount: 10_000)
    result = request.confirm_purchase!(actual_amount: 12_000, purchased_on: Date.current)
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
    request.approve!(amount: 10_000)
    request.confirm_purchase!(actual_amount: 8_000, purchased_on: Date.current)
    assert_raises(PurchaseRequest::InvalidTransitionError) do
      request.confirm_purchase!(actual_amount: 9_000, purchased_on: Date.current)
    end
    assert_equal 1, PurchasedEquipment.where(purchase_request_id: request.id).count
  end

  test "購入日が未来なら拒否して状態を変えない" do
    create_budget
    request = create_request
    request.approve!(amount: 10_000)
    assert_raises(PurchaseRequest::InvalidInputError) do
      request.confirm_purchase!(actual_amount: 3_000, purchased_on: Date.tomorrow)
    end
    assert request.reload.approved?
  end

  test "無効備品では新規申請できない" do
    equipment = create_equipment
    equipment.update!(active: false)
    request = PurchaseRequest.new(user: create_user, equipment: equipment, quantity: 2)
    assert_not request.valid?
  end

  test "状態に応じて承認情報のNULLを検証" do
    request = create_request
    request.status = :approved
    assert_not request.valid?
  end
end
