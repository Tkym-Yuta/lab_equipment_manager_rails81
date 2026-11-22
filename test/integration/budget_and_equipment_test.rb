require "test_helper"

class BudgetAndEquipmentTest < ActionDispatch::IntegrationTest
  def setup
    @admin = create_user(admin: true)
    @equipment = create_equipment
    @budget = create_budget(amount: 10_000)
    post session_path, params: { email: @admin.email, password: "password123" }
  end

  test "予算を超過する減額も成功" do
    request = create_request(user: @admin, equipment: @equipment)
    request.approve!(amount: 9_000)
    patch admin_budget_path(@budget), params: { budget: { amount: 2_000 } }
    assert_redirected_to admin_budgets_path
    assert_equal 2_000, @budget.reload.amount
    assert_equal(-7_000, @budget.remaining_amount)
  end

  test "マスタ単価変更は承認済み申請に影響しない" do
    request = create_request(user: @admin, equipment: @equipment)
    request.approve!(amount: 9_000)
    patch admin_equipment_path(@equipment), params: { equipment: { unit_price: 12_000, active: "1" } }
    assert_redirected_to admin_equipment_index_path
    assert request.reload.approved?
    assert_equal 10_000, request.unit_price_at_approval
  end
end
