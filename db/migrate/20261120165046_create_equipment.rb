class CreateEquipment < ActiveRecord::Migration[8.1]
  def change
    create_table :equipment do |t|
      t.string :name, null: false
      t.integer :unit_price, null: false
      t.boolean :active, null: false, default: true

      t.timestamps
    end
    add_index :equipment, :name, unique: true

    add_check_constraint :equipment,
                         "unit_price >= 0",
                         name: "equipment_unit_price_non_negative"
  end
end
