class EquipmentController < ApplicationController
  def index
    @equipment = Equipment.where(active: true).order(:name)
  end
end
