class PurchasedEquipmentsController < ApplicationController
  def index
    @purchased_equipments = PurchasedEquipment.includes(purchase_request: [:equipment, :user])
                                              .order(purchased_on: :desc, id: :desc)
  end
end
