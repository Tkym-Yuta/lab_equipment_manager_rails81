class Admin::UsersController < Admin::BaseController
  def index
    @users = User.order(:name, :id)
  end

  def new
    @user = User.new(admin: false)
  end

  def create
    @user = User.new(user_params)
    # 英数字からなる10文字のパスワードを生成
    @initial_password = SecureRandom.alphanumeric(10)
    @user.password = @initial_password
    @user.password_confirmation = @initial_password
    if @user.save
      # レスポンスをキャッシュに保存させない　＋　別ページに移動する際、移動元のこのページを知らせない
      response.headers["Cache-Control"] = "no-store"
      response.headers["Pragma"] = "no-cache"
      response.headers["Referrer-Policy"] = "no-referrer"
      render :created, status: :created
    else
      @initial_password = nil
      render :new, status: :unprocessable_entity
    end
  end

  def update_status
    value = params[:active]

    unless %w[true false].include?(value)
      return redirect_to admin_users_path,
                         alert: "状態の指定が正しくありません。",
                         status: :see_other
    end

    user = User.find_by!(id: params[:id], admin: false)

    if user.update(active: value == "true")
      message = user.active? ? "ユーザーを有効にしました。" : "ユーザーを無効にしました。"
      redirect_to admin_users_path, notice: message, status: :see_other
    else
      redirect_to admin_users_path,
                  alert: user.errors.full_messages.join("、"),
                  status: :see_other
    end
  end

  private

  def user_params
    params.require(:user).permit(:name, :email, :admin)
  end
end
