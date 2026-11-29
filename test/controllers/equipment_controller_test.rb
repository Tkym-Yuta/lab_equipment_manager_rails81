require "test_helper"

class EquipmentControllerTest < ActionDispatch::IntegrationTest
  def setup
    @user = users(:michael)
  end

  test "login user should see equipment_index" do
    log_in_as(@user)
    assert_redirected_to purchase_requests_path
    get "/equipment"
    assert_response :success
    assert_select "h1", "申請できる備品"
  end

  test "active equipment should be visible and inactive not" do
    log_in_as(@user)
    get "/equipment"
    assert_response :success
    # 有効な備品が表示される
    assert_select "body", text: /テスト用モニター/, count: 1
    # 無効な備品は表示されない
    assert_select "body", text: /テスト用旧型モニター/, count: 0
  end

  test "not logged in user should be redirected to login_path" do
    get "/equipment"
    assert_redirected_to login_path
  end
end
