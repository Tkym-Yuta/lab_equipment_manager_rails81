class PurchasedEquipment < ApplicationRecord
  self.table_name = "purchased_equipments"
  belongs_to :purchase_request
  has_one :equipment, through: :purchase_request

  validates :actual_amount, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0,
                            less_than_or_equal_to: 2_147_483_647 }
  validates :purchased_on, presence: true
  validate :purchased_on_is_not_future

  def quantity
    purchase_request.quantity
  end

  private

  def purchased_on_is_not_future
    return if purchased_on.blank?
    if purchased_on > Date.current
      errors.add(:purchased_on, "は未来の日付にできません")
    elsif purchased_on < Date.new(1000, 1, 1)
      errors.add(:purchased_on, "は1000年1月1日以降の日付にしてください")
    end
  end
end
