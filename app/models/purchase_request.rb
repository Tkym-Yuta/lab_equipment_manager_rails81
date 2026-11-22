class PurchaseRequest < ApplicationRecord
  class BusinessError < StandardError; end
  class InvalidTransitionError < BusinessError; end
  class BudgetUnavailableError < BusinessError; end
  class InsufficientBudgetError < BusinessError; end
  class InvalidInputError < BusinessError; end

  MAX_AMOUNT = 2_147_483_647

  belongs_to :user
  belongs_to :equipment
  belongs_to :budget, optional: true
  has_one :purchased_equipment, dependent: :restrict_with_exception

  enum :status, { submitted: 0, approved: 1, rejected: 2, purchased: 3, canceled: 4 }

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 1,
                            less_than_or_equal_to: MAX_AMOUNT }
  validates :approved_amount, numericality: { only_integer: true,
            greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_AMOUNT }, allow_nil: true
  validates :unit_price_at_approval, numericality: { only_integer: true,
            greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_AMOUNT }, allow_nil: true
  validate :approval_fields_match_status
  validate :equipment_active_on_create, on: :create

  def reference_amount
    equipment.unit_price * quantity
  end

  # 正規表現により1.5 / 1e3 / 空文字の暗黙の整数化を防ぐ。
  def self.parse_amount!(value, field_name: "金額")
    parsed = if value.is_a?(Integer)
      value
    elsif value.is_a?(String) && value.match?(/\A(?:0|[1-9]\d*)\z/)
      value.to_i
    end
    unless parsed && parsed.between?(0, MAX_AMOUNT)
      raise InvalidInputError, "#{field_name}は0以上#{MAX_AMOUNT}以下の整数で入力してください"
    end
    parsed
  end

  # 全ての予算関連操作は Budget -> PurchaseRequest のロック順序に統一する。
  # budget.with_lockのロッキングリードが、最新値を読み取る起点となる。
  def approve!(amount:)
    parsed_amount = self.class.parse_amount!(amount, field_name: "承認額")
    year = Budget.fiscal_year_for
    target_budget = Budget.find_by(fiscal_year: year)
    raise BudgetUnavailableError, "#{year}年度の予算が未登録です" unless target_budget

    target_budget.with_lock do
      with_lock do
        require_status!(:submitted)
        # 承認日時の年度が境界をまたいで変わったら、再送信を要求する。
        now = Time.current
        actual_year = Budget.fiscal_year_for(now.to_date)
        raise BusinessError, "年度が切り替わりました。再度承認してください" if actual_year != target_budget.fiscal_year

        # 0円承認でも残額が負なら新規承認を拒否する。
        remaining = target_budget.remaining_amount
        if remaining.negative? || parsed_amount > remaining
          shortage = [parsed_amount - remaining, 0].max
          raise InsufficientBudgetError, "予算不足です（残額 #{remaining}円、不足 #{shortage}円）"
        end

        equipment.lock!
        update!(status: :approved, approved_amount: parsed_amount,
                budget: target_budget, unit_price_at_approval: equipment.unit_price,
                approved_at: now)
      end
    end
    self
  end

  def reject!
    with_lock do
      require_status!(:submitted)
      update!(status: :rejected)
    end
    self
  end

  # 購入結果は承認額を更新せずに記録する。予算残額が負でも購入は成功。
  def confirm_purchase!(actual_amount:, purchased_on:)
    parsed_amount = self.class.parse_amount!(actual_amount, field_name: "実購入額")
    date = parse_purchase_date!(purchased_on)
    target_budget = Budget.find_by(id: budget_id)
    raise InvalidTransitionError, "承認済みの申請のみ購入確定できます" unless target_budget

    result = nil
    target_budget.with_lock do
      with_lock do
        require_status!(:approved)
        raise BusinessError, "購入記録が既に存在します" if purchased_equipment.present?

        PurchasedEquipment.create!(purchase_request: self,
                                   actual_amount: parsed_amount,
                                   purchased_on: date)
        update!(status: :purchased)
        # 同じBudgetロック下で計算し、その時点での値を完了通知に使用。
        remaining = target_budget.remaining_amount
        result = { fiscal_year: target_budget.fiscal_year, remaining_amount: remaining,
                   overrun_amount: [0, -remaining].max,
                   approval_overrun_amount: [0, parsed_amount - approved_amount].max }
      end
    end
    result
  end

  def cancel!
    target_budget = Budget.find_by(id: budget_id)
    raise InvalidTransitionError, "承認済みの申請のみ購入中止できます" unless target_budget
    target_budget.with_lock do
      with_lock do
        require_status!(:approved)
        update!(status: :canceled)
      end
    end
    self
  end

  private

  def require_status!(expected)
    raise InvalidTransitionError, "最新の申請状態を確認してください" unless status == expected.to_s
  end

  def parse_purchase_date!(value)
    date = case value
    when Date then value
    when String then Date.iso8601(value) rescue nil
    end
    raise InvalidInputError, "購入日が正しくありません" unless date && date <= Date.current
    date
  end

  def approval_fields_match_status
    values = [budget_id, approved_amount, unit_price_at_approval, approved_at]
    consistent = submitted? || rejected? ? values.all?(&:nil?) : values.none?(&:nil?)
    errors.add(:base, "承認情報と申請状態が一致していません") unless consistent
  end

  def equipment_active_on_create
    errors.add(:equipment, "は現在申請できません") if equipment && !equipment.active?
  end
end
