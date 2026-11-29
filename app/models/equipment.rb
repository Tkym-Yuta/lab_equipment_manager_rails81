class Equipment < ApplicationRecord
  has_many :purchase_requests, dependent: :restrict_with_exception

  validates :name, presence: true,
    length: { maximum: 255 },
    uniqueness: { case_sensitive: false }
  validates :unit_price, presence: true,
    numericality: { only_integer: true, greater_than_or_equal_to: 0,
                    less_than: 2_147_483_648 }

  validate :unit_price_format

  private
    # 単価の形式が0または先頭に0のない整数であるかを検証
    def unit_price_format
      raw = unit_price_before_type_cast

      unless (raw.is_a?(String) || raw.is_a?(Integer)) &&
              raw.to_s.match?(/\A(?:0|[1-9]\d*)\z/)
        errors.add(:unit_price, "は0または先頭に0のない整数で入力してください")
      end
    end
end
