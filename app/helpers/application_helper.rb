module ApplicationHelper
  STATUS_LABELS = {
    "submitted" => "申請済み", "approved" => "承認済み",
    "rejected" => "却下", "purchased" => "購入済み", "canceled" => "購入中止"
  }.freeze

  def yen(value)
    value.nil? ? "—" : "#{number_with_delimiter(value)}円"
  end

  def request_status_label(request)
    STATUS_LABELS.fetch(request.status, request.status)
  end

  def remaining_badge(budget)
    return "予算未登録" unless budget
    budget.remaining_amount.negative? ? "予算超過 #{yen(budget.overrun_amount)}" : "残額 #{yen(budget.remaining_amount)}"
  end
end
