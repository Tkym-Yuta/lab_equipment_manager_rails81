require "test_helper"

class PurchaseRequestTest < ActiveSupport::TestCase
  def setup
    travel_to Time.zone.local(2031, 6, 1, 12)

    @user = users(:michael)

    @equipment = Equipment.create!(
      name: "申請テスト備品#{SecureRandom.hex(4)}",
      unit_price: 1_000,
      active: true
    )

    @budget = Budget.create!(
      fiscal_year: 2031,
      amount: 100_000
    )
  end

  def teardown
    travel_back
  end

  test "数量は1以上の整数である" do
    request = new_request(quantity: 1)
    assert request.valid?

    [ 0, -1, nil, "1.5" ].each do |quantity|
      request = new_request(quantity: quantity)

      assert_not request.valid?, "#{quantity.inspect}は無効であるべきです"
      assert request.errors[:quantity].any?
    end
  end

  test "予算がなくても申請できるが承認はできない" do
    @budget.destroy!

    request = create_request

    assert request.submitted?
    assert_nil request.budget_id

    assert_not request.approve(amount: "1000")
    assert request.errors.any?
    assert request.reload.submitted?
  end

  test "承認額が残額と同額なら承認できる" do
    request = create_request

    assert request.approve(amount: "100000"),
           request.errors.full_messages.join("、")

    assert request.reload.approved?
    assert_equal 100_000, request.approved_amount
    assert_equal 0, @budget.remaining_amount
  end

  test "承認額が残額を1円超える場合は承認できない" do
    request = create_request

    assert_not request.approve(amount: "100001")
    assert request.errors.any?

    assert request.reload.submitted?
    assert_nil request.approved_amount
    assert_equal 100_000, @budget.remaining_amount
  end

  test "残額が負の場合は0円の承認もできない" do
    first_request = create_request
    assert first_request.approve(amount: "50000")

    @budget.change_amount!(new_amount: "40000")

    second_request = create_request

    assert_not second_request.approve(amount: "0")
    assert second_request.reload.submitted?
    assert_equal(-10_000, @budget.remaining_amount)
  end

  test "不正な承認額では承認できない" do
    [ "", "-1", "1.5", "1e3", "2147483648" ].each do |amount|
      request = create_request

      assert_not request.approve(amount: amount),
                 "#{amount.inspect}は承認できないべきです"

      assert request.reload.submitted?
    end
  end

  test "承認時の参考単価と承認額は備品の単価変更後も保持される" do
    request = create_request

    assert request.approve(amount: "3000")

    @equipment.update!(unit_price: 2_000)

    request.reload

    assert_equal 1_000, request.unit_price_at_approval
    assert_equal 3_000, request.approved_amount
    assert_equal 2_000, request.equipment.reload.unit_price
  end

  test "申請済みの申請を却下できる" do
    request = create_request

    assert request.reject
    assert request.reload.rejected?
    assert_nil request.budget_id
    assert_nil request.approved_amount
  end

  test "承認済みの申請を購入中止すると確保額が解放される" do
    request = create_request
    assert request.approve(amount: "50000")

    assert_equal 50_000, @budget.reserved_amount

    assert request.cancel

    assert request.reload.canceled?
    assert_equal 0, @budget.reserved_amount
    assert_equal 100_000, @budget.remaining_amount
    assert_nil request.purchased_equipment
  end

  test "承認額を超えて購入でき承認額は変わらない" do
    request = create_request
    assert request.approve(amount: "50000")

    result = request.confirm_purchase(
      actual_amount: "60000",
      purchased_on: Date.current.iso8601
    )

    assert result, request.errors.full_messages.join("、")

    request.reload

    assert request.purchased?
    assert_equal 50_000, request.approved_amount
    assert_equal 60_000, request.purchased_equipment.actual_amount

    assert_equal 10_000, result[:approval_overrun_amount]
    assert_equal 40_000, result[:remaining_amount]
    assert_equal 0, result[:overrun_amount]
  end

  test "予算を超過しても購入できる" do
    request = create_request
    assert request.approve(amount: "50000")

    @budget.change_amount!(new_amount: "40000")

    result = request.confirm_purchase(
      actual_amount: "60000",
      purchased_on: Date.current.iso8601
    )

    assert result, request.errors.full_messages.join("、")

    assert request.reload.purchased?
    assert_equal(-20_000, result[:remaining_amount])
    assert_equal 20_000, result[:overrun_amount]
  end

  test "不正な実購入額では購入記録を作成しない" do
    request = create_request
    assert request.approve(amount: "50000")

    assert_no_difference "PurchasedEquipment.count" do
      result = request.confirm_purchase(
        actual_amount: "-1",
        purchased_on: Date.current.iso8601
      )

      assert_not result
    end

    assert request.reload.approved?
  end

  test "未来日では購入記録を作成しない" do
    request = create_request
    assert request.approve(amount: "50000")

    assert_no_difference "PurchasedEquipment.count" do
      result = request.confirm_purchase(
        actual_amount: "50000",
        purchased_on: Date.tomorrow.iso8601
      )

      assert_not result
    end

    assert request.reload.approved?
  end

  test "購入済みの申請を再度購入確定できない" do
    request = create_request
    assert request.approve(amount: "50000")

    assert request.confirm_purchase(
      actual_amount: "50000",
      purchased_on: Date.current.iso8601
    )

    assert_no_difference "PurchasedEquipment.count" do
      assert_not request.confirm_purchase(
        actual_amount: "50000",
        purchased_on: Date.current.iso8601
      )
    end

    assert request.reload.purchased?
  end

  private

  def new_request(quantity: 1)
    PurchaseRequest.new(
      user: @user,
      equipment: @equipment,
      quantity: quantity
    )
  end

  def create_request(quantity: 1)
    PurchaseRequest.create!(
      user: @user,
      equipment: @equipment,
      quantity: quantity
    )
  end
end
