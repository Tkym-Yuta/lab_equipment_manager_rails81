class PurchasedEquipment < ApplicationRecord
  self.table_name = "purchased_equipments"
  belongs_to :purchase_request
  has_one :equipment, through: :purchase_request

  validates :actual_amount, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0,
                            less_than_or_equal_to: 2_147_483_647 }
  validate :purchased_on_is_valid

  def quantity
    purchase_request.quantity
  end

  private

  def purchased_on_is_valid
    date = purchased_on
    input = purchased_on_before_type_cast
    # フォームの文字列は、変換後の日付を YYYY-MM-DD で表した値と一致する必要がある。
    if date.is_a?(Date) && (input.is_a?(Date) || input == date.iso8601)
      errors.add(:purchased_on, "は未来の日付にできません") if date > Date.current
    else
      errors.add(:purchased_on, "は正しい日付を入力してください")
    end
  end
end
