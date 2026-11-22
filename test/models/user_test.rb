require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "ユーザーを作成しパスワード認証できる" do
    user = create_user
    assert user.authenticate("password123")
    assert_not user.authenticate("wrong")
    assert_not user.admin?
    assert_not_equal "password123", user.password_digest
  end

  test "名前とメールアドレスは必須" do
    user = User.new(name: "", email: "", password: "password123")
    assert_not user.valid?
  end

  test "メールは正規化され重複を拒否する" do
    create_user(email: "test@example.com")
    other = User.new(name: "別人", email: " TEST@EXAMPLE.COM ", password: "password123")
    assert_not other.valid?
    assert_equal "test@example.com", other.email
  end

  test "8文字未満のパスワードを拒否" do
    user = User.new(name: "短い", email: "short@example.com", password: "short")
    assert_not user.valid?
  end
end
