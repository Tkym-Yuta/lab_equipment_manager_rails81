require "test_helper"

class Admin::UsersControllerTest < ActionDispatch::IntegrationTest
  def setup
    @admin = users(:michael)
    @not_admin = users(:member)
  end

  test "not logged in user should not access user index" do
    get admin_users_path
    assert_redirected_to login_path
  end

  test "not logged in user should not access new user page" do
    get new_admin_user_path
    assert_redirected_to login_path
  end

  test "not logged in user should not create user" do
    assert_no_difference "User.count" do
      post admin_users_path, params: {
        user: {
          name: "Test User",
          email: "new-user@example.com",
          admin: false
        }
      }
    end

    assert_redirected_to login_path
  end

  test "not admin user should not access user index" do
    log_in_as(@not_admin)
    assert is_logged_in?

    get admin_users_path
    assert_redirected_to root_path
  end

  test "not admin user should not access new user page" do
    log_in_as(@not_admin)
    assert is_logged_in?

    get new_admin_user_path
    assert_redirected_to root_path
  end

  test "not admin user should not create user" do
    log_in_as(@not_admin)
    assert is_logged_in?

    assert_no_difference "User.count" do
      post admin_users_path, params: {
        user: {
          name: "Test User",
          email: "new-user@example.com",
          admin: false
        }
      }
    end

    assert_redirected_to root_path
  end

  test "admin user can access user index and new page" do
    log_in_as(@admin)
    assert is_logged_in?

    get admin_users_path
    assert_response :success

    get new_admin_user_path
    assert_response :success
  end

  test "admin user can create a user" do
    log_in_as(@admin)
    assert is_logged_in?

    assert_difference "User.count", 1 do
      post admin_users_path, params: {
        user: {
          name: "Test User",
          email: "new-user@example.com",
          admin: false
        }
      }
    end

    assert_response :created

    user = User.find_by(email: "new-user@example.com")
    assert_not_nil user
    assert_equal "Test User", user.name
    assert_not user.admin?
    assert user.active?
  end

  test "disabling a member ends their access and preserves their requests" do
    purchase_request = @not_admin.purchase_requests.create!(equipment: equipment(:active_equipment), quantity: 1)
    credentials = { session: { email: @not_admin.email, password: "password" } }
    member_browser = open_session
    member_browser.post login_path, params: credentials
    member_browser.assert_redirected_to root_path

    log_in_as(@admin)
    patch update_status_admin_user_path(@not_admin), params: { active: "false" }
    assert_response :see_other
    assert_redirected_to admin_users_path
    assert_not @not_admin.reload.active?
    follow_redirect!
    assert_select "form[action=?] button", update_status_admin_user_path(@not_admin), text: "有効にする"

    member_browser.get purchase_requests_path
    member_browser.assert_redirected_to login_path
    member_browser.post login_path, params: credentials
    member_browser.assert_response :unprocessable_entity

    get purchase_request_path(purchase_request)
    assert_response :success
    assert_select ".lab-request-origin dd", text: @not_admin.name

    patch update_status_admin_user_path(@not_admin), params: { active: "true" }
    assert_redirected_to admin_users_path
    assert @not_admin.reload.active?

    member_browser.get purchase_requests_path
    member_browser.assert_redirected_to login_path
    member_browser.post login_path, params: credentials
    member_browser.assert_redirected_to root_path
  end

  test "a member cannot update user status" do
    log_in_as(@not_admin)

    patch update_status_admin_user_path(@not_admin), params: { active: "false" }

    assert_redirected_to root_path
    assert @not_admin.reload.active?
  end

  test "an administrator account cannot be disabled from the user list" do
    log_in_as(@admin)

    patch update_status_admin_user_path(@admin), params: { active: "false" }

    assert_response :not_found
    assert @admin.reload.active?
  end

  test "an invalid status value does not disable a user" do
    log_in_as(@admin)

    patch update_status_admin_user_path(@not_admin), params: { active: "invalid" }

    assert_redirected_to admin_users_path
    assert @not_admin.reload.active?
  end
end
