require "test_helper"

class BudgetTest < ActiveSupport::TestCase
  test "予算額は0以上・年度は一意" do
    create_budget(amount: 0)
    assert_not Budget.new(fiscal_year: Budget.fiscal_year_for, amount: 2).valid?
    assert_not Budget.new(fiscal_year: 2020, amount: -1).valid?
  end

  test "承認済み確保と購入額を別計算しマイナス残額を表現" do
    budget = create_budget(amount: 10_000)
    request = create_request
    request.approve!(amount: 8_000)
    assert_equal 8_000, budget.reserved_amount
    assert_equal 0, budget.spent_amount
    request.confirm_purchase!(actual_amount: 12_000, purchased_on: Date.current)
    assert_equal 0, budget.reserved_amount
    assert_equal 12_000, budget.spent_amount
    assert_equal(-2_000, budget.remaining_amount)
    assert_equal 2_000, budget.overrun_amount
  end

  test "予算減額は既存支出より少なくても実行できる" do
    budget = create_budget(amount: 10_000)
    request = create_request
    request.approve!(amount: 8_000)
    budget.change_amount!(new_amount: 1_000)
    assert_equal(-7_000, budget.remaining_amount)
  end

  test "年度境界は4月1日" do
    assert_equal 2025, Budget.fiscal_year_for(Date.new(2026, 3, 31))
    assert_equal 2026, Budget.fiscal_year_for(Date.new(2026, 4, 1))
  end
end
