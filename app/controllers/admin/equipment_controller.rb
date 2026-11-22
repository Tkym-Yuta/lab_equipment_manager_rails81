class Admin::EquipmentController < Admin::BaseController
  before_action :set_equipment, only: [:edit, :update]

  def index
    @equipment = Equipment.order(:name)
  end

  def new
    @equipment_item = Equipment.new(active: true)
  end

  def create
    @equipment_item = Equipment.new(equipment_create_params)
    unless valid_price?(params.dig(:equipment, :unit_price))
      @equipment_item.errors.add(:unit_price, "は0以上の整数で入力してください")
      return render :new, status: :unprocessable_entity
    end
    if @equipment_item.save
      redirect_to admin_equipment_index_path, notice: "備品を登録しました"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit; end

  def update
    # 名前は更新不可。既存の承認済み申請には一切触れない。
    unless valid_price?(params.dig(:equipment, :unit_price))
      @equipment_item.assign_attributes(equipment_update_params)
      @equipment_item.errors.add(:unit_price, "は0以上の整数で入力してください")
      return render :edit, status: :unprocessable_entity
    end
    if @equipment_item.update(equipment_update_params)
      redirect_to admin_equipment_index_path, notice: "備品を更新しました"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def valid_price?(raw)
    raw.is_a?(String) && raw.match?(/\A(?:0|[1-9]\d*)\z/) && raw.to_i <= 2_147_483_647
  end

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
