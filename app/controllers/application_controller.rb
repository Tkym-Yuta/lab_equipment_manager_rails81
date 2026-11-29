class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  include SessionsHelper
  before_action :logged_in_user

  private
    # ログイン済みユーザかどうか確認
    def logged_in_user
      unless logged_in?
        flash[:danger] = "ログインしてください。"
        redirect_to login_path, status: :see_other
      end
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
