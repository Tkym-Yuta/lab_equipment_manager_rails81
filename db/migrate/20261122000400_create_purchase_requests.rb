class CreatePurchaseRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :purchase_requests do |t|
      t.references :user, null: false, foreign_key: true
      t.references :equipment, null: false, foreign_key: { to_table: :equipment }
      t.references :budget, null: true, foreign_key: true
      t.integer :quantity, null: false
      t.integer :status, null: false, default: 0
      t.integer :approved_amount
      t.integer :unit_price_at_approval
      t.datetime :approved_at
      t.timestamps
    end

    add_check_constraint :purchase_requests, "quantity >= 1", name: "pr_quantity_positive"
    add_check_constraint :purchase_requests, "approved_amount >= 0", name: "pr_approved_amount_nonnegative"
    add_check_constraint :purchase_requests, "unit_price_at_approval >= 0", name: "pr_unit_price_nonnegative"
    add_check_constraint :purchase_requests, "status IN (0, 1, 2, 3, 4)", name: "pr_status_valid"
    add_check_constraint :purchase_requests, <<~SQL.squish, name: "pr_approval_fields_valid"
      (
        (status IN (0, 2) AND budget_id IS NULL AND approved_amount IS NULL
          AND unit_price_at_approval IS NULL AND approved_at IS NULL)
        OR
        (status IN (1, 3, 4) AND budget_id IS NOT NULL AND approved_amount IS NOT NULL
          AND unit_price_at_approval IS NOT NULL AND approved_at IS NOT NULL)
      )
    SQL
  end
end
