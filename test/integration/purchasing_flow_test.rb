require "test_helper"

class PurchasingFlowTest < ActionDispatch::IntegrationTest
  def setup
    @admin = create_user(email: "admin@example.com", admin: true)
    @member = create_user
    @equipment = create_equipment
    @budget = create_budget(amount: 10_000)
  end

  test "メンバーが申請し管理者が承認・超過購入記録" do
    sign_in(@member)
    get equipment_index_path
    assert_response :success
    post purchase_requests_path,
         params: { purchase_request: { equipment_id: @equipment.id, quantity: 1 } }
    assert_redirected_to purchase_requests_path
    request = @member.purchase_requests.last
    assert request.submitted?

    delete session_path
    sign_in(@admin)
    patch approve_admin_purchase_request_path(request), params: { approved_amount: 10_000 }
    assert_redirected_to purchase_requests_path
    assert request.reload.approved?

    patch confirm_purchase_admin_purchase_request_path(request),
          params: { actual_amount: 12_000, purchased_on: Date.current.iso8601, confirmed: "1" }
    assert_redirected_to purchase_requests_path
    assert request.reload.purchased?
    assert_equal(-2_000, @budget.remaining_amount)
    follow_redirect!
    assert_match(/予算を2000円超過/, response.body)
  end

  test "購入確認のチェックなしでは購入できない" do
    request = create_request(user: @member, equipment: @equipment)
    request.approve(amount: 10_000)
    sign_in(@admin)
    patch confirm_purchase_admin_purchase_request_path(request),
          params: { actual_amount: 12_000, purchased_on: Date.current.iso8601 }
    assert_response :unprocessable_entity
    assert request.reload.approved?
    assert_equal 0, PurchasedEquipment.count
  end

  test "予算変動を理由に購入確定を止めない" do
    request = create_request(user: @member, equipment: @equipment)
    request.approve(amount: 9_000)
    @budget.change_amount!(new_amount: 0)
    sign_in(@admin)
    patch confirm_purchase_admin_purchase_request_path(request),
          params: { actual_amount: 10_000, purchased_on: Date.current.iso8601, confirmed: "1" }
    assert_redirected_to purchase_requests_path
    assert request.reload.purchased?
  end

  test "購入中止と購入確定は片方のみ成立" do
    request = create_request(user: @member, equipment: @equipment)
    request.approve(amount: 8_000)
    sign_in(@admin)
    patch cancel_admin_purchase_request_path(request)
    assert request.reload.canceled?
    patch confirm_purchase_admin_purchase_request_path(request),
          params: { actual_amount: 8_000, purchased_on: Date.current.iso8601, confirmed: "1" }
    assert_response :unprocessable_entity
    assert_equal 0, PurchasedEquipment.count
  end

  test "無効備品には新しい申請を作らせない" do
    @equipment.update!(active: false)
    sign_in(@member)
    post purchase_requests_path, params: { purchase_request: { equipment_id: @equipment.id, quantity: 1 } }
    assert_response :unprocessable_entity
    assert_equal 0, PurchaseRequest.count
  end

  test "管理者は表示範囲と状態を組み合わせて絞り込める" do
    own = create_request(user: @admin, equipment: @equipment)
    other = create_request(user: @member, equipment: @equipment)
    pending = create_request(user: @member, equipment: @equipment, quantity: 2)
    assert own.approve(amount: 1_000)
    assert other.approve(amount: 1_000)
    sign_in(@admin)

    get purchase_requests_path, params: { status: "unknown", sort: "unknown", scope: "unknown" }
    assert_response :success
    assert_select "tbody a", count: 1
    assert_select "tbody a[href=?]", purchase_request_path(pending, status: "actionable", sort: "oldest", scope: "all")

    get purchase_requests_path, params: { status: "approved", sort: "newest", scope: "mine" }
    assert_response :success
    assert_select "tbody a", count: 1
    assert_select "tbody a[href=?]", purchase_request_path(own, status: "approved", sort: "newest", scope: "mine")

    filters = { status: "all", sort: "price_desc", scope: "all" }
    get purchase_requests_path, params: filters
    assert_response :success
    assert_select "tbody a" do |links|
      expected_links = [pending, own, other].map { |request| purchase_request_path(request, **filters) }
      assert_equal expected_links, links.map { |link| link["href"] }
    end
  end

  test "一般ユーザーの一覧はURLの指定に関係なく自分の申請を全状態で表示する" do
    own = create_request(user: @member, equipment: @equipment)
    other = create_request(user: @admin, equipment: @equipment)
    assert other.approve(amount: 1_000)
    sign_in(@member)

    get purchase_requests_path, params: { status: "approved", scope: "all" }
    assert_response :success
    assert_select "tbody a", count: 1
    assert_select "tbody a[href=?]", purchase_request_path(own, status: "all", sort: "oldest", scope: "mine")
  end

  private

  def sign_in(user)
    post session_path, params: { email: user.email, password: "password123" }
  end
end
