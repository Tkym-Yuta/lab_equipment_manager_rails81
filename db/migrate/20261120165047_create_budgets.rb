class CreateBudgets < ActiveRecord::Migration[8.1]
  def change
    create_table :budgets do |t|
      t.integer :fiscal_year, null: false
      t.integer :amount, null: false

      t.timestamps
    end
    add_index :budgets, :fiscal_year, unique: true

    add_check_constraint :budgets,
                         "amount >= 0",
                         name: "budgets_amount_non_negative"
  end
end
