class Admin::BaseController < ApplicationController
  before_action :admin_user

  private

  def admin_user
    return if current_user&.admin?
    redirect_to root_path,
                alert: "管理者のみ利用できます",
                status: :see_other
  end
end
