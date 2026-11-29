class PurchaseRequestsController < ApplicationController
  def index
    # 一般メンバーは自分の申請のみ
    # 管理者は、表示範囲に応じて全申請または自分の申請
    if current_user.admin? && params[:scope] != "mine"
      requests = PurchaseRequest.all
      @scope_filter = "all"
    else
      requests = current_user.purchase_requests
      @scope_filter = "mine"
    end

    @status_filter = "all"

    if current_user.admin?
      @status_filter = params[:status]

      if PurchaseRequest.statuses.key?(@status_filter)
        requests = requests.where(status: @status_filter)
      elsif @status_filter != "all"
        # 未指定または不正な値なら「要対応」
        @status_filter = "actionable"
        requests = requests.where(status: :submitted)
      end

      @current_budget = Budget.find_by(
        fiscal_year: Budget.fiscal_year_for
      )
    end

    requests = requests.includes(:user, :equipment)

    @sort_filter = params[:sort]

    case @sort_filter
    when "oldest"
      @purchase_requests = requests.order(created_at: :asc, id: :asc)

    when "newest"
      @purchase_requests = requests.order(created_at: :desc, id: :desc)

    when "price_desc"
      @purchase_requests = requests
        .joins(:equipment)
        .order(
          Arel.sql("equipment.unit_price * purchase_requests.quantity DESC"),
          id: :asc
        )

    else
      # 未指定・不正な値の場合は状態順
      @sort_filter = "status"

      @purchase_requests = requests.order(
        Arel.sql(<<~SQL.squish),
          CASE purchase_requests.status
            WHEN 0 THEN 0
            WHEN 1 THEN 1
            WHEN 3 THEN 2
            WHEN 2 THEN 3
            WHEN 4 THEN 4
            ELSE 5
          END ASC
        SQL
        created_at: :desc,
        id: :desc
      )
    end

    # 絞り込み・並び替えの後にページネーションを適用
    @purchase_requests = @purchase_requests.page(params[:page]).per(20)
  end

  def show
    @purchase_request = visible_requests
      .includes(:equipment, :user, :budget, :purchased_equipment)
      .find(params[:id])

    @return_query = { status: params[:status], sort: params[:sort], scope: params[:scope] }.compact
    @budget = budget_for(@purchase_request) if current_user.admin?
  end

  def new
    @equipment = Equipment.find_by(
      id: params[:equipment_id],
      active: true
    )

    unless @equipment
      return redirect_to equipment_index_path,
                         alert: "申請可能な備品を選択してください"
    end

    @purchase_request = PurchaseRequest.new(
      equipment: @equipment,
      quantity: 1
    )
  end

  def create
    attributes = purchase_request_params

    @equipment = Equipment.find_by(id: attributes[:equipment_id])

    unless @equipment
      return redirect_to equipment_index_path,
                         alert: "備品を選択してください"
    end

    # 申請者はフォームから受け取らず、ログイン中のユーザーにする
    @purchase_request = current_user.purchase_requests.new(
      equipment: @equipment,
      quantity: attributes[:quantity]
    )

    # 備品をロックし、ロック取得後の有効状態を確認してから保存する
    created = @equipment.with_lock do
      if @equipment.active?
        @purchase_request.save
      else
        @purchase_request.errors.add(:equipment, "は現在申請できません")
        false
      end
    end

    if created
      redirect_to purchase_requests_path, notice: "購入を申請しました"
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def visible_requests
    if current_user.admin?
      PurchaseRequest.all
    else
      current_user.purchase_requests
    end
  end

  def budget_for(purchase_request)
    if purchase_request.submitted?
      Budget.find_by(fiscal_year: Budget.fiscal_year_for)
    elsif purchase_request.rejected?
      nil
    else
      purchase_request.budget
    end
  end

  def purchase_request_params
    params.require(:purchase_request).permit(:equipment_id, :quantity)
  end
end
