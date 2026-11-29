class EquipmentController < ApplicationController
  def index
    @equipments = Equipment
      .where(active: true)
      .order(:name, :id)
      .page(params[:page])
      .per(20)
  end
end
