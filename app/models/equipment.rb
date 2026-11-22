class Equipment < ApplicationRecord
  self.table_name = "equipment"
  has_many :purchase_requests, dependent: :restrict_with_exception

  validates :name, presence: true, length: { maximum: 255 },
            uniqueness: { case_sensitive: false }
  validates :unit_price, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0,
                            less_than_or_equal_to: 2_147_483_647 }
  validates :active, inclusion: { in: [true, false] }
end
