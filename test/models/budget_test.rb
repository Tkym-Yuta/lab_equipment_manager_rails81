require "test_helper"

class BudgetTest < ActiveSupport::TestCase
  def setup
    travel_to Time.zone.local(2031, 6, 1, 12)

    @user = users(:michael)

    @equipment = Equipment.create!(
      name: "予算テスト備品#{SecureRandom.hex(4)}",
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

  test "予算額は0以上で上限以下の整数" do
    [ 0, 1, 2_147_483_647 ].each do |amount|
      budget = Budget.new(fiscal_year: 2032, amount: amount)

      assert budget.valid?, "#{amount}円は有効であるべきです"
    end

    [ -1, 2_147_483_648, nil ].each do |amount|
      budget = Budget.new(fiscal_year: 2032, amount: amount)

      assert_not budget.valid?, "#{amount.inspect}は無効であるべきです"
      assert budget.errors[:amount].any?
    end
  end

  test "年度は重複できない" do
    duplicate = Budget.new(fiscal_year: 2031, amount: 1_000)

    assert_not duplicate.valid?
    assert duplicate.errors[:fiscal_year].any?
  end

  test "会計年度は4月に切り替わる" do
    assert_equal 2030, Budget.fiscal_year_for(Date.new(2031, 3, 31))
    assert_equal 2031, Budget.fiscal_year_for(Date.new(2031, 4, 1))
  end

  test "承認額を確保額に計上し購入後は実購入額を支出に計上する" do
    request = create_request

    assert request.approve(amount: "50000"),
           request.errors.full_messages.join("、")

    assert_equal 50_000, @budget.reserved_amount
    assert_equal 0, @budget.spent_amount
    assert_equal 50_000, @budget.remaining_amount

    result = request.confirm_purchase(
      actual_amount: "60000",
      purchased_on: Date.current.iso8601
    )

    assert result, request.errors.full_messages.join("、")

    assert_equal 0, @budget.reserved_amount
    assert_equal 60_000, @budget.spent_amount
    assert_equal 40_000, @budget.remaining_amount
    assert_equal 0, @budget.overrun_amount
  end

  test "予算額の減額で残額が負になっても更新できる" do
    request = create_request
    assert request.approve(amount: "50000")

    result = @budget.change_amount!(new_amount: "40000")

    assert_equal 40_000, @budget.reload.amount
    assert_equal(-10_000, @budget.remaining_amount)
    assert_equal 10_000, @budget.overrun_amount

    assert_equal(-10_000, result[:remaining_amount])
    assert_equal 10_000, result[:overrun_amount]
  end

  private

  def create_request(quantity: 1)
    PurchaseRequest.create!(
      user: @user,
      equipment: @equipment,
      quantity: quantity
    )
  end
end
