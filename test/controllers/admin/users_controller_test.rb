require "test_helper"

class Admin::UsersControllerTest < ActionDispatch::IntegrationTest
  def setup
    @admin = users(:michael)
    @not_admin = users(:inactive)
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
  end
end
