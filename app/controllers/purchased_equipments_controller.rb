class PurchasedEquipmentsController < ApplicationController
  def index
    @purchased_equipments = PurchasedEquipment
      .joins(:purchase_request)
      .where(
        purchase_requests: {
          status: PurchaseRequest.statuses.fetch("purchased")
        }
      )
      .includes(purchase_request: :equipment)
      .order(purchased_on: :desc, id: :desc)
  end
end
