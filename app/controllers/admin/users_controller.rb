class Admin::UsersController < Admin::BaseController
  def index
    @users = User.order(:name, :id)
  end

  def new
    @user = User.new(admin: false)
  end

  def create
    @user = User.new(user_params)
    @initial_password = SecureRandom.urlsafe_base64(24)
    @user.password = @initial_password
    @user.password_confirmation = @initial_password
    if @user.save
      response.headers["Cache-Control"] = "no-store"
      response.headers["Pragma"] = "no-cache"
      response.headers["Referrer-Policy"] = "no-referrer"
      render :created, status: :created
    else
      @initial_password = nil
      render :new, status: :unprocessable_entity
    end
  end

  private

  def user_params
    params.require(:user).permit(:name, :email, :admin)
  end
end
