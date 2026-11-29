require "test_helper"

class PurchaseRequestFlowTest < ActionDispatch::IntegrationTest
  def setup
    travel_to Time.zone.local(2031, 6, 1, 12)

    @admin = users(:michael)
    @member = users(:inactive)

    @equipment = Equipment.create!(
      name: "統合テスト備品#{SecureRandom.hex(4)}",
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

  test "未ログインでは申請一覧へアクセスできない" do
    get purchase_requests_path

    assert_redirected_to login_path
  end

  test "一般メンバーは有効な備品を申請できる" do
    log_in_as(@member)

    assert_difference "PurchaseRequest.count", 1 do
      post purchase_requests_path, params: {
        purchase_request: {
          equipment_id: @equipment.id,
          quantity: 2
        }
      }
    end

    request = PurchaseRequest.order(:id).last

    assert_equal @member.id, request.user_id
    assert_equal @equipment.id, request.equipment_id
    assert_equal 2, request.quantity
    assert request.submitted?
    assert_nil request.budget_id

    assert_redirected_to purchase_requests_path
  end

  test "一般メンバーは無効な備品を申請できない" do
    log_in_as(@member)
    @equipment.update!(active: false)

    assert_no_difference "PurchaseRequest.count" do
      post purchase_requests_path, params: {
        purchase_request: {
          equipment_id: @equipment.id,
          quantity: 1
        }
      }
    end

    assert_response :unprocessable_entity
  end

  test "数量が0なら申請できない" do
    log_in_as(@member)

    assert_no_difference "PurchaseRequest.count" do
      post purchase_requests_path, params: {
        purchase_request: {
          equipment_id: @equipment.id,
          quantity: 0
        }
      }
    end

    assert_response :unprocessable_entity
  end

  test "一般メンバーは他人の申請詳細を閲覧できない" do
    request = create_request(user: @admin)

    log_in_as(@member)

    get purchase_request_path(request)

    assert_response :not_found
  end

  test "一般メンバーは管理者の承認操作を実行できない" do
    request = create_request(user: @member)

    log_in_as(@member)

    patch approve_admin_purchase_request_path(request), params: {
      approved_amount: "50000"
    }

    assert_redirected_to root_path
    assert request.reload.submitted?
    assert_nil request.approved_amount
  end

  test "管理者は申請を承認できる" do
    request = create_request(user: @member)

    log_in_as(@admin)

    patch approve_admin_purchase_request_path(request), params: {
      approved_amount: "50000"
    }

    assert_redirected_to purchase_requests_path
    assert request.reload.approved?
    assert_equal 50_000, request.approved_amount
    assert_equal 50_000, @budget.remaining_amount
  end

  test "予算不足の場合は承認できない" do
    request = create_request(user: @member)

    log_in_as(@admin)

    patch approve_admin_purchase_request_path(request), params: {
      approved_amount: "100001"
    }

    assert_response :unprocessable_entity
    assert_select "#error_explanation"
    assert request.reload.submitted?
    assert_equal 100_000, @budget.remaining_amount
  end

  test "確認チェックがなければ購入確定できない" do
    request = create_request(user: @member)
    assert request.approve(amount: "50000")

    log_in_as(@admin)

    assert_no_difference "PurchasedEquipment.count" do
      patch confirm_purchase_admin_purchase_request_path(request), params: {
        actual_amount: "60000",
        purchased_on: Date.current.iso8601,
        confirmed: "0"
      }
    end

    assert_response :unprocessable_entity
    assert_select "#error_explanation"
    assert request.reload.approved?
  end

  test "管理者は承認額を超える購入を確定できる" do
    request = create_request(user: @member)
    assert request.approve(amount: "50000")

    log_in_as(@admin)

    assert_difference "PurchasedEquipment.count", 1 do
      patch confirm_purchase_admin_purchase_request_path(request), params: {
        actual_amount: "60000",
        purchased_on: Date.current.iso8601,
        confirmed: "1"
      }
    end

    assert_redirected_to purchase_requests_path

    request.reload

    assert request.purchased?
    assert_equal 50_000, request.approved_amount
    assert_equal 60_000, request.purchased_equipment.actual_amount
    assert_equal 40_000, @budget.remaining_amount
  end

  test "予算超過でも購入確定し超過を通知する" do
    request = create_request(user: @member)
    assert request.approve(amount: "50000")

    @budget.change_amount!(new_amount: "40000")

    log_in_as(@admin)

    assert_difference "PurchasedEquipment.count", 1 do
      patch confirm_purchase_admin_purchase_request_path(request), params: {
        actual_amount: "60000",
        purchased_on: Date.current.iso8601,
        confirmed: "1"
      }
    end

    assert_redirected_to purchase_requests_path
    assert request.reload.purchased?
    assert_equal(-20_000, @budget.remaining_amount)

    follow_redirect!

    assert_match(/2031年度.*20,?000円.*超過/, response.body)
  end

  private

  def create_request(user:)
    PurchaseRequest.create!(
      user: user,
      equipment: @equipment,
      quantity: 1
    )
  end
end
