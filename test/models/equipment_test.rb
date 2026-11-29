require "test_helper"

class EquipmentTest < ActiveSupport::TestCase
  def setup
    @equipment = Equipment.new(
      name: "モデルテスト用備品",
      unit_price: 1000,
      active: true
    )
  end

  test "equipment should be valid" do
    assert @equipment.valid?
  end

  test "name should be present" do
    @equipment.name = "   "

    assert_not @equipment.valid?
    assert @equipment.errors[:name].any?
  end

  test "name should be unique" do
    @equipment.save!

    duplicate = Equipment.new(
      name: @equipment.name,
      unit_price: 500,
      active: true
    )

    assert_not duplicate.valid?
    assert duplicate.errors[:name].any?
  end

  test "unit price can be zero" do
    @equipment.unit_price = 0

    assert @equipment.valid?
  end

  test "unit price should be present" do
    @equipment.unit_price = nil

    assert_not @equipment.valid?
    assert @equipment.errors[:unit_price].any?
  end

  test "unit price should not be negative" do
    @equipment.unit_price = -1

    assert_not @equipment.valid?
    assert @equipment.errors[:unit_price].any?
  end

  test "unit price should be an integer" do
    @equipment.unit_price = "1.5"

    assert_not @equipment.valid?
    assert @equipment.errors[:unit_price].any?
  end

  test "unit price should not accept invalid strings" do
    [ "abc", "10abc" ].each do |value|
      @equipment.unit_price = value

      assert_not @equipment.valid?, "#{value.inspect} should be invalid"
      assert @equipment.errors[:unit_price].any?
    end
  end

  test "unit price should not exceed the integer column limit" do
    @equipment.unit_price = 2_147_483_648

    assert_not @equipment.valid?
    assert @equipment.errors[:unit_price].any?
  end

  test "inactive equipment should be valid" do
    @equipment.active = false

    assert @equipment.valid?
  end

  test "new equipment should be active by default" do
    equipment = Equipment.new

    assert equipment.active?
  end
end
