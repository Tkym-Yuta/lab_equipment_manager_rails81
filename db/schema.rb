# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_30_030827) do
  create_table "budgets", charset: "utf8mb4", collation: "utf8mb4_0900_ai_ci", force: :cascade do |t|
    t.integer "fiscal_year", null: false
    t.integer "amount", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fiscal_year"], name: "index_budgets_on_fiscal_year", unique: true
    t.check_constraint "`amount` >= 0", name: "budgets_amount_non_negative"
  end

  create_table "equipment", charset: "utf8mb4", collation: "utf8mb4_0900_ai_ci", force: :cascade do |t|
    t.string "name", null: false
    t.integer "unit_price", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_equipment_on_name", unique: true
    t.check_constraint "`unit_price` >= 0", name: "equipment_unit_price_non_negative"
  end

  create_table "purchase_requests", charset: "utf8mb4", collation: "utf8mb4_0900_ai_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "equipment_id", null: false
    t.bigint "budget_id"
    t.integer "quantity", null: false
    t.integer "status", default: 0, null: false
    t.integer "approved_amount"
    t.integer "unit_price_at_approval"
    t.datetime "approved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["budget_id"], name: "index_purchase_requests_on_budget_id"
    t.index ["equipment_id"], name: "index_purchase_requests_on_equipment_id"
    t.index ["user_id"], name: "index_purchase_requests_on_user_id"
    t.check_constraint "((`status` in (0,2)) and (`budget_id` is null) and (`approved_amount` is null) and (`unit_price_at_approval` is null) and (`approved_at` is null)) or ((`status` in (1,3,4)) and (`budget_id` is not null) and (`approved_amount` is not null) and (`unit_price_at_approval` is not null) and (`approved_at` is not null))", name: "purchase_requests_approval_fields_valid"
    t.check_constraint "(`approved_amount` is null) or (`approved_amount` >= 0)", name: "purchase_requests_approved_amount_non_negative"
    t.check_constraint "(`unit_price_at_approval` is null) or (`unit_price_at_approval` >= 0)", name: "purchase_requests_last_approved_unit_price_non_negative"
    t.check_constraint "`quantity` >= 1", name: "purchase_requests_quantity_positive"
    t.check_constraint "`status` in (0,1,2,3,4)", name: "purchase_requests_status_valid"
  end

  create_table "purchased_equipments", charset: "utf8mb4", collation: "utf8mb4_0900_ai_ci", force: :cascade do |t|
    t.bigint "purchase_request_id", null: false
    t.integer "actual_amount", null: false
    t.date "purchased_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["purchase_request_id"], name: "index_purchased_equipments_on_purchase_request_id", unique: true
    t.check_constraint "`actual_amount` >= 0", name: "purchased_equipments_actual_amount_non_negative"
  end

  create_table "users", charset: "utf8mb4", collation: "utf8mb4_0900_ai_ci", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "active", default: true, null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "purchase_requests", "budgets"
  add_foreign_key "purchase_requests", "equipment"
  add_foreign_key "purchase_requests", "users"
  add_foreign_key "purchased_equipments", "purchase_requests"
end
