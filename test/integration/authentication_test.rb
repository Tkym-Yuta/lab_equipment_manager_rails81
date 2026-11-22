require "test_helper"

class AuthenticationTest < ActionDispatch::IntegrationTest
  def setup
    @admin = create_user(email: "admin@example.com", admin: true)
    @member = create_user
  end

  test "未ログインユーザーをログインに誘導" do
    get root_path
    assert_redirected_to new_session_path
  end

  test "ログインしログアウトできる" do
    post session_path, params: { email: @member.email, password: "password123" }
    assert_redirected_to root_path
    get root_path
    assert_response :success
    delete session_path
    assert_redirected_to new_session_path
  end

  test "一般ユーザーに管理画面を許可しない" do
    sign_in(@member)
    get admin_users_path
    assert_redirected_to root_path
    get admin_budgets_path
    assert_redirected_to root_path
  end

  test "管理者がユーザー一覧を閲覧できる" do
    sign_in(@admin)
    get admin_users_path
    assert_response :success
    assert_select "td", text: @member.email
  end

  test "一般ユーザーは他人の申請詳細を閲覧できない" do
    request = create_request(user: @admin)
    sign_in(@member)
    get purchase_request_path(request)
    assert_response :not_found
  end

  test "管理者の新規登録時に初期パスワードをレスポンスで表示" do
    sign_in(@admin)
    post admin_users_path, params: { user: { name: "新規ユーザー", email: "new@example.com", admin: "0" } }
    assert_response :created
    assert_match(/no-store/, response.headers["Cache-Control"])
    assert_select ".secret-block code"
    assert User.find_by(email: "new@example.com").present?
  end

  private

  def sign_in(user)
    post session_path, params: { email: user.email, password: "password123" }
  end
end
