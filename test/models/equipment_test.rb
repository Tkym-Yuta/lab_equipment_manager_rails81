require "test_helper"

class EquipmentTest < ActiveSupport::TestCase
  test "名前一意・単価非負" do
    create_equipment
    assert_not Equipment.new(name: "モニター", unit_price: 100).valid?
    assert_not Equipment.new(name: "別名", unit_price: -1).valid?
  end

  test "無効化しても既存申請は保持される" do
    request = create_request
    request.equipment.update!(active: false, unit_price: 15_000)
    assert request.reload.submitted?
    assert_equal 15_000, request.equipment.reload.unit_price
  end

  test "単価変更しても承認済み申請の状態と承認時単価は維持される" do
    create_budget
    request = create_request
    request.approve!(amount: 10_000)
    request.equipment.update!(unit_price: 12_000)
    assert request.reload.approved?
    assert_equal 10_000, request.unit_price_at_approval
    assert_equal 10_000, request.approved_amount
  end
end
