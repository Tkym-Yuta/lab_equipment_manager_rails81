class PurchaseRequest < ApplicationRecord
  MAX_AMOUNT = 2_147_483_647

  belongs_to :user
  belongs_to :equipment
  belongs_to :budget, optional: true
  has_one :purchased_equipment, autosave: true, dependent: :restrict_with_exception

  enum :status, { submitted: 0, approved: 1, rejected: 2, purchased: 3, canceled: 4 }

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 1,
                            less_than_or_equal_to: MAX_AMOUNT }
  validates :approved_amount, numericality: { only_integer: true,
            greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_AMOUNT }, allow_nil: true
  validates :unit_price_at_approval, numericality: { only_integer: true,
            greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_AMOUNT }, allow_nil: true
  validate :approval_fields_match_status

  def reference_amount
    equipment.unit_price * quantity
  end

  # 予算を扱う操作では、予算 → 申請の順にロックする。
  def approve(amount:)
    raw_amount = amount.to_s
    # 「1.5」や「1e3」を to_i で切り詰めた値で承認しない。
    unless raw_amount.match?(/\A(?:0|[1-9]\d*)\z/) && raw_amount.to_i <= MAX_AMOUNT
      return fail_with("承認額は0以上#{MAX_AMOUNT}以下の整数で入力してください")
    end
    amount = raw_amount.to_i

    year = Budget.fiscal_year_for
    target_budget = Budget.find_by(fiscal_year: year)
    return fail_with("#{year}年度の予算が未登録です") unless target_budget

    target_budget.with_lock do
      with_lock do
        return fail_with("申請済みの申請のみ承認できます") unless submitted?

        now = Time.current
        if Budget.fiscal_year_for(now.to_date) != target_budget.fiscal_year
          return fail_with("年度が切り替わりました。再度承認してください")
        end

        remaining = target_budget.remaining_amount
        if amount > remaining
          return fail_with("予算不足です（残額 #{remaining}円、不足 #{amount - remaining}円）")
        end

        equipment.lock!
        update(status: :approved, approved_amount: amount, budget: target_budget,
               unit_price_at_approval: equipment.unit_price, approved_at: now)
      end
    end
  end

  def reject
    with_lock do
      return fail_with("申請済みの申請のみ却下できます") unless submitted?

      update(status: :rejected)
    end
  end

  def confirm_purchase(actual_amount:, purchased_on:)
    target_budget = Budget.find_by(id: budget_id)
    return fail_with("承認済みの申請のみ購入確定できます") unless target_budget

    # ロックを保持したまま、update が失敗したときは保存処理だけを取り消せるようにする。
    target_budget.with_lock(requires_new: true, joinable: false) do
      lock!
      return fail_with("承認済みの申請のみ購入確定できます") unless approved?
      return fail_with("購入記録が既に存在します") if purchased_equipment.present?

      # build はレコードを作るだけ。update で申請と購入記録を一緒に保存する。
      purchase = build_purchased_equipment(actual_amount: actual_amount, purchased_on: purchased_on)
      unless update(status: :purchased)
        reload
        return fail_with(purchase.errors.full_messages.join("、")) if purchase.errors.any?

        errors.add(:base, "購入を確定できませんでした") if errors.empty?
        return false
      end

      remaining = target_budget.remaining_amount
      { fiscal_year: target_budget.fiscal_year, remaining_amount: remaining,
        overrun_amount: [0, -remaining].max,
        approval_overrun_amount: [0, purchase.actual_amount - approved_amount].max }
    end
  end

  def cancel
    target_budget = Budget.find_by(id: budget_id)
    return fail_with("承認済みの申請のみ購入中止できます") unless target_budget

    target_budget.with_lock do
      with_lock do
        return fail_with("承認済みの申請のみ購入中止できます") unless approved?

        update(status: :canceled)
      end
    end
  end

  private

  def fail_with(message)
    errors.clear
    errors.add(:base, message)
    false
  end

  def approval_fields_match_status
    values = [budget_id, approved_amount, unit_price_at_approval, approved_at]
    if submitted? || rejected?
      consistent = values.all?(&:nil?)
    else
      consistent = values.none?(&:nil?)
    end
    errors.add(:base, "承認情報と申請状態が一致していません") unless consistent
  end
end
