class Admin::EquipmentController < Admin::BaseController
  before_action :set_equipment, only: [ :edit, :update ]
  def index
    @equipment = Equipment.order(:name)
  end

  def new
    @equipment_item = Equipment.new(active: true)
  end

  def create
    @equipment_item = Equipment.new(equipment_create_params)

    if @equipment_item.save
      redirect_to admin_equipment_index_path, notice: "備品を登録しました"
    else
      render :new, status: :unprocessable_entity
    end
  end
  def edit
  end

  def update
    if @equipment_item.update(equipment_update_params)
      redirect_to admin_equipment_index_path, notice: "備品を更新しました"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

    def set_equipment
      @equipment_item = Equipment.find(params[:id])
    end

    def equipment_create_params
      params.require(:equipment).permit(:name, :unit_price)
    end

    def equipment_update_params
      params.require(:equipment).permit(:unit_price, :active)
    end
end
