class Budget < ApplicationRecord
  has_many :purchase_requests, dependent: :restrict_with_exception

  validates :fiscal_year, presence: true,
            numericality: { only_integer: true }, uniqueness: true
  validates :amount, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0,
                            less_than_or_equal_to: 2_147_483_647 }

  def self.fiscal_year_for(date = Date.current)
    date.month >= 4 ? date.year : date.year - 1
  end

  def reserved_amount
    purchase_requests.approved.sum(:approved_amount)
  end

  def spent_amount
    PurchasedEquipment.joins(:purchase_request)
      .where(purchase_requests: { budget_id: id, status: PurchaseRequest.statuses.fetch("purchased") })
      .sum(:actual_amount)
  end

  def remaining_amount
    amount - reserved_amount - spent_amount
  end

  def overrun_amount
    [0, -remaining_amount].max
  end

  # 他の予算関連業務と同じ行をロックして更新する。
  def change_amount!(new_amount:)
    with_lock do
      raw = new_amount.to_s
      if !raw.match?(/\A(?:0|[1-9]\d*)\z/) || raw.to_i > 2_147_483_647
        errors.add(:amount, "は0以上の整数で入力してください")
        raise ActiveRecord::RecordInvalid, self
      end
      update!(amount: raw.to_i)
      { fiscal_year: fiscal_year, remaining_amount: remaining_amount, overrun_amount: overrun_amount }
    end
  end
end
