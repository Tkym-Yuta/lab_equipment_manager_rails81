class SessionsController < ApplicationController
  skip_before_action :logged_in_user, only: [ :new, :create ]
  def new
  end

  def create
    @user = User.find_by(email: params[:session][:email].downcase, active: true)
    if @user&.authenticate(params[:session][:password])
      reset_session
      log_in @user
      if @user.admin?
        redirect_to purchase_requests_path
      else
        redirect_to root_path
      end

    else
      flash.now[:danger] = "メールアドレスまたはパスワードが正しくありません。"
      render "new", status: :unprocessable_entity
    end
  end

  def destroy
    log_out
    redirect_to login_path, status: :see_other
  end
end
