class Admin::BudgetsController < Admin::BaseController
  before_action :set_budget, only: [:edit, :update]

  def index
    @budgets = Budget.order(fiscal_year: :desc)
  end

  def new
    @budget = Budget.new(fiscal_year: Budget.fiscal_year_for)
  end

  def create
    @budget = Budget.new(budget_create_params)
    raw = params.dig(:budget, :amount).to_s
    unless raw.match?(/\A(?:0|[1-9]\d*)\z/) && raw.to_i <= 2_147_483_647
      @budget.errors.add(:amount, "は0以上の整数で入力してください")
      return render :new, status: :unprocessable_entity
    end
    if @budget.save
      redirect_to admin_budgets_path, notice: "年度予算を登録しました"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit; end

  def update
    # 変更後に残額が負でも予算更新を許す。最新残額を成功通知に含める。
    raw_amount = params.require(:budget)[:amount]
    result = @budget.change_amount!(new_amount: raw_amount)
    if result[:overrun_amount].positive?
      redirect_to admin_budgets_path, notice: "年度予算を変更しました",
                  alert: "#{result[:fiscal_year]}年度は#{result[:overrun_amount]}円超過しています"
    else
      redirect_to admin_budgets_path, notice: "年度予算を変更しました"
    end
  rescue ActiveRecord::RecordInvalid => e
    @budget.errors.add(:base, e.message) if @budget.errors.empty?
    render :edit, status: :unprocessable_entity
  end

  private

  def set_budget
    @budget = Budget.find(params[:id])
  end

  def budget_create_params
    params.require(:budget).permit(:fiscal_year, :amount)
  end
end
