class Admin::BudgetsController < Admin::BaseController
  before_action :set_budget, only: [ :edit, :update ]

  def index
    @budgets = Budget.order(fiscal_year: :desc)
  end

  def new
    @budget = Budget.new(fiscal_year: Budget.fiscal_year_for)
  end

  def create
    @budget = Budget.new(budget_create_params)

    if @budget.save
      redirect_to admin_budgets_path, notice: "年度予算を登録しました"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    result = @budget.change_amount!(
      new_amount: budget_update_params[:amount]
    )

    if result[:overrun_amount].positive?
      redirect_to admin_budgets_path,
                  notice: "年度予算を変更しました",
                  alert: "#{result[:fiscal_year]}年度は" \
                         "#{result[:overrun_amount]}円超過しています",
                  status: :see_other
    else
      redirect_to admin_budgets_path,
                  notice: "年度予算を変更しました",
                  status: :see_other
    end
  rescue ActiveRecord::RecordInvalid => e
    # 別のレコードの保存失敗まで、予算の入力エラーとして扱わない
    raise unless e.record.equal?(@budget)

    render :edit, status: :unprocessable_entity
  end

  private

  def set_budget
    @budget = Budget.find(params[:id])
  end

  def budget_create_params
    params.require(:budget).permit(:fiscal_year, :amount)
  end

  def budget_update_params
    params.require(:budget).permit(:amount)
  end
end
