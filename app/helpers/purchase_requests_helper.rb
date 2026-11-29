module PurchaseRequestsHelper
  def purchase_request_status_label(purchase_request)
    labels = {
      "submitted" => "申請済み",
      "approved" => "承認済み",
      "rejected" => "却下",
      "purchased" => "購入済み",
      "canceled" => "購入中止"
    }

    labels.fetch(purchase_request.status, "不明")
  end
end
