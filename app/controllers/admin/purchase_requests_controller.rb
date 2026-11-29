class Admin::PurchaseRequestsController < Admin::BaseController
  before_action :set_purchase_request

  # 承認の処理　：　モデルから
  def approve
    @approval_amount_input = params[:approved_amount]
    return show_error unless @purchase_request.approve(amount: @approval_amount_input)

    redirect_to purchase_requests_path(**request_list_params), notice: "申請を承認しました"
  end

  def reject
    return show_error unless @purchase_request.reject

    redirect_to purchase_requests_path(**request_list_params), notice: "申請を却下しました"
  end

  def confirm_purchase
    @actual_amount_input = params[:actual_amount]
    @purchased_on_input = params[:purchased_on]
    @confirmation_checked = params[:confirmed] == "1"
    # チェックがあるか確認
    unless @confirmation_checked
      @purchase_request.errors.add(:base, "購入の事実と内容の確認が必要です")
      return show_error
    end
    result = @purchase_request.confirm_purchase(actual_amount: @actual_amount_input,
                                                purchased_on: @purchased_on_input)
    return show_error unless result

    success_message = "購入を確定しました"
    if result[:approval_overrun_amount].positive?
      success_message += "（当初承認額との差額 +#{result[:approval_overrun_amount]}円）"
    end
    warning = if result[:overrun_amount].positive?
      "#{result[:fiscal_year]}年度の予算を#{result[:overrun_amount]}円超過しています"
    end
    redirect_to purchase_requests_path(**request_list_params), notice: success_message, alert: warning
  end

  def cancel
    return show_error unless @purchase_request.cancel

    redirect_to purchase_requests_path(**request_list_params), notice: "購入を中止しました"
  end

  private

    def set_purchase_request
      @purchase_request = PurchaseRequest.includes(:equipment, :user, :budget, :purchased_equipment).find(params[:id])
    end

    def show_error
      @error_message = @purchase_request.errors.full_messages.join("、")
      @purchase_request.reload
      @budget = @purchase_request.submitted? ?
        Budget.find_by(fiscal_year: Budget.fiscal_year_for) : @purchase_request.budget
      @return_query = { status: params[:return_status], sort: params[:return_sort],
                        scope: params[:return_scope] }.compact
      render "purchase_requests/show", status: :unprocessable_entity
    end
end
