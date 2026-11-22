class ApplicationController < ActionController::Base
  include SessionsHelper
  helper_method :current_user, :logged_in?
  before_action :require_login

  private

  def require_login
    return if logged_in?
    redirect_to new_session_path, alert: "ログインしてください"
  end

  # 画面の戻り先に使う値をホワイトリストで制限する。
  def request_list_params
    {
      status: params[:return_status].presence,
      sort: params[:return_sort].presence,
      scope: params[:return_scope].presence
    }.compact
  end
end
