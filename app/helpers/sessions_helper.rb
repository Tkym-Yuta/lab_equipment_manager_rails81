module SessionsHelper
  # 渡されたユーザでログインする
  def log_in(user)
    session[:user_id] = user.id
  end

  # 現在ログインしているユーザーを返す（いる場合）
  def current_user
    user_id = session[:user_id]
    return unless user_id

    @current_user ||= User.find_by(id: user_id, active: true)
    session.delete(:user_id) unless @current_user
    @current_user
  end

  # 渡されたユーザがカレントユーザであれば、trueを返す
  def current_user?(user)
    !user.nil? && user == current_user
  end

  # ユーザーがログインしていればtrue、その他ならfalse を返す
  def logged_in?
    !current_user.nil?
  end

  # 現在のユーザをログアウトする
  def log_out
    reset_session
    @current_user = nil
  end

  # アクセスしようとした URLを保存する
  # def store_location
  #   session[:forwarding_url] = request.original_url if request.get?
  # end
end
