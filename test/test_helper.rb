ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "minitest/reporters"
Minitest::Reporters.use! Minitest::Reporters::ProgressReporter.new

class ActiveSupport::TestCase
  parallelize(workers: 1)

  def create_user(email: "member@example.com", admin: false)
    User.create!(name: "テストユーザー", email: email,
                 password: "password123", password_confirmation: "password123", admin: admin)
  end

  def create_equipment(name: "モニター", price: 10_000)
    Equipment.create!(name: name, unit_price: price, active: true)
  end

  def create_budget(amount: 50_000, year: Budget.fiscal_year_for)
    Budget.create!(fiscal_year: year, amount: amount)
  end

  def create_request(user: nil, equipment: nil, quantity: 1)
    PurchaseRequest.create!(user: user || create_user,
                            equipment: equipment || create_equipment, quantity: quantity)
  end
end
