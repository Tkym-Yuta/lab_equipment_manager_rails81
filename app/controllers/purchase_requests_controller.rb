class PurchaseRequestsController < ApplicationController
  def index
    @scope_filter = %w[all mine].include?(params[:scope]) ? params[:scope] : "all"
    @sort_filter = %w[oldest newest price_desc].include?(params[:sort]) ? params[:sort] : "oldest"
    available_status = %w[actionable all submitted approved rejected purchased canceled]
    @status_filter = available_status.include?(params[:status]) ? params[:status] : "actionable"

    requests = if current_user.admin? && @scope_filter == "all"
      PurchaseRequest.all
    else
      current_user.purchase_requests
    end
    if current_user.admin?
      requests = requests.where(status: :submitted) if @status_filter == "actionable"
      if PurchaseRequest.statuses.key?(@status_filter)
        requests = requests.where(status: PurchaseRequest.statuses.fetch(@status_filter))
      end
      @current_budget = Budget.find_by(fiscal_year: Budget.fiscal_year_for)
    else
      @status_filter = "all"
      @scope_filter = "mine"
    end

    requests = requests.includes(:user, :equipment)
    @purchase_requests = case @sort_filter
    when "newest" then requests.order(created_at: :desc, id: :desc)
    when "price_desc"
      requests.joins(:equipment)
              .order(Arel.sql("equipment.unit_price * purchase_requests.quantity DESC"), id: :asc)
    else requests.order(created_at: :asc, id: :asc)
    end
  end

  def show
    @purchase_request = visible_requests.includes(:equipment, :user, :budget, :purchased_equipment)
                                        .find(params[:id])
    @return_query = { status: params[:status], sort: params[:sort], scope: params[:scope] }.compact
    @budget = budget_for(@purchase_request) if current_user.admin?
  end

  def new
    @equipment = Equipment.find_by(id: params[:equipment_id], active: true)
    unless @equipment
      return redirect_to equipment_index_path, alert: "申請可能な備品を選択してください"
    end
    @purchase_request = PurchaseRequest.new(equipment: @equipment, quantity: 1)
  end

  def create
    @equipment = Equipment.find_by(id: purchase_request_params[:equipment_id])
    unless @equipment
      return redirect_to equipment_index_path, alert: "備品を選択してください"
    end

    @purchase_request = current_user.purchase_requests.new(equipment: @equipment,
                                  quantity: purchase_request_params[:quantity])
    raw_quantity = purchase_request_params[:quantity].to_s
    unless raw_quantity.match?(/\A[1-9]\d*\z/) && raw_quantity.to_i <= 2_147_483_647
      @purchase_request.errors.add(:quantity, "は1以上の整数で入力してください")
      return render :new, status: :unprocessable_entity
    end

    # 無効化との競合を防ぐ。備品行をロック中に申請を保存。
    created = false
    @equipment.with_lock do
      @purchase_request.errors.add(:equipment, "は現在申請できません") unless @equipment.active?
      created = @purchase_request.save if @purchase_request.errors.empty?
    end
    if created
      redirect_to purchase_requests_path, notice: "購入を申請しました"
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def visible_requests
    current_user.admin? ? PurchaseRequest.all : current_user.purchase_requests
  end

  def budget_for(request)
    if request.submitted?
      Budget.find_by(fiscal_year: Budget.fiscal_year_for)
    elsif request.rejected?
      nil
    else
      request.budget
    end
  end

  def purchase_request_params
    params.require(:purchase_request).permit(:equipment_id, :quantity)
  end
end
