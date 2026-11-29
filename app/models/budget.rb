class Budget < ApplicationRecord
  has_many :purchase_requests, dependent: :restrict_with_exception

  validates :fiscal_year,
            presence: true,
            numericality: { only_integer: true },
            uniqueness: true

  validates :amount,
            presence: true,
            numericality: {
              only_integer: true,
              greater_than_or_equal_to: 0,
              less_than_or_equal_to: 2_147_483_647
            }

  def self.fiscal_year_for(date = Date.current)
    date.month >= 4 ? date.year : date.year - 1
  end

  # 承認済み・未購入の申請の承認額
  def reserved_amount
    purchase_requests.approved.sum(:approved_amount)
  end

  # 購入済み申請に紐づく実購入額
  def spent_amount
    PurchasedEquipment
      .joins(:purchase_request)
      .where(
        purchase_requests: {
          budget_id: id,
          status: PurchaseRequest.statuses.fetch("purchased")
        }
      )
      .sum(:actual_amount)
  end

  def remaining_amount
    # 申請を実装後、有効化
    amount - reserved_amount - spent_amount
  end

  def overrun_amount
    [ 0, -remaining_amount ].max
  end

  # 同じ年度の予算に関わる操作と共通の行をロックする
  def change_amount!(new_amount:)
    with_lock do
      # amountの妥当性はモデルのバリデーションで検証する
      update!(amount: new_amount)

      # 残額を一度だけ計算し、同じ値から超過額を求める
      remaining = remaining_amount

      {
        fiscal_year: fiscal_year,
        remaining_amount: remaining,
        overrun_amount: [ 0, -remaining ].max
      }
    end
  end
end
