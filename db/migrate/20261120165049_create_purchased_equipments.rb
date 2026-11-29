class CreatePurchasedEquipments < ActiveRecord::Migration[8.1]
  def change
    create_table :purchased_equipments do |t|
      t.references :purchase_request,
                    null: false,
                    foreign_key: true,
                    index: { unique: true }
      t.integer :actual_amount, null: false
      t.date :purchased_on, null: false

      t.timestamps
    end
    add_check_constraint :purchased_equipments,
                         "actual_amount >= 0",
                         name: "purchased_equipments_actual_amount_non_negative"
  end
end
