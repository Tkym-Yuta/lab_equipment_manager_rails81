require "test_helper"

class UsersCreateTest < ActionDispatch::IntegrationTest
  def setup
    @admin = users(:michael)
    @member = users(:member)

    log_in_as(@admin)
    assert is_logged_in?
  end

  test "admin can view user list and visit registration page" do
    get admin_users_path
    assert_response :success

    # 各ユーザーの氏名・メールアドレス・権限・状態が同じ行に表示される
    [
      [ @admin, "管理者" ],
      [ @member, "メンバー" ]
    ].each do |user, role|
      row = css_select("tbody tr").find do |tr|
        tr.css("td").first(4).map { |td| td.text.strip } ==
          [ user.name, user.email, role, "有効" ]
      end

      assert_not_nil row, "#{user.name} の情報が一覧に表示されていません"
    end

    assert_select "form[action=?] button", update_status_admin_user_path(@member), text: "無効にする"
    assert_select "form[action=?]", update_status_admin_user_path(@admin), count: 0

    # 登録リンクの表示とリンク先を確認
    assert_select "a[href=?]", new_admin_user_path, text: "新規ユーザー登録"

    get new_admin_user_path
    assert_response :success
    assert_select "form[action=?]", admin_users_path
  end

  test "admin can register user and see initial password" do
    get new_admin_user_path
    assert_response :success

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

    # 完了画面に登録情報が表示される
    assert_select "body", text: /Test User/
    assert_select "body", text: /new-user@example\.com/
    assert_select "body", text: /メンバー/

    # 表示された初期パスワードを取得する
    assert_select "#initial-password", count: 1
    initial_password = css_select("#initial-password").first.text.strip

    assert_match(/\A[a-zA-Z0-9]{10}\z/, initial_password)

    # 表示されたパスワードで登録ユーザーを認証できる
    user = User.find_by!(email: "new-user@example.com")
    assert user.authenticate(initial_password)

    # 成功画面をキャッシュしない
    assert_includes response.headers["Cache-Control"], "no-store"

    # 初期パスワードをflashやセッションに保存していない
    assert_not_includes flash.to_hash.to_s, initial_password
    assert_not_includes session.to_hash.to_s, initial_password
  end

  test "invalid user is not registered and input is retained" do
    get new_admin_user_path
    assert_response :success

    assert_no_difference "User.count" do
      post admin_users_path, params: {
        user: {
          name: "入力済みの名前",
          email: "invalid-email",
          admin: true
        }
      }
    end

    assert_response :unprocessable_entity

    # shared/errorsで表示しているメッセージ
    assert_select "#error_explanation", text: /入力内容を確認してください/

    # 入力値がフォームに残っている
    assert_select "input[name=?][value=?]",
                  "user[name]", "入力済みの名前"
    assert_select "input[name=?][value=?]",
                  "user[email]", "invalid-email"
    assert_select "select[name=?] option[value=?][selected]",
                  "user[admin]", "true"
  end

  test "user without name is not registered" do
    assert_no_difference "User.count" do
      post admin_users_path, params: {
        user: {
          name: "",
          email: "new-user@example.com",
          admin: false
        }
      }
    end

    assert_response :unprocessable_entity
    assert_select "#error_explanation", text: /入力内容を確認してください/
  end

  test "user with existing email is not registered" do
    assert_no_difference "User.count" do
      post admin_users_path, params: {
        user: {
          name: "別のユーザー",
          email: @admin.email,
          admin: false
        }
      }
    end

    assert_response :unprocessable_entity
    assert_select "#error_explanation", text: /入力内容を確認してください/
  end
end
