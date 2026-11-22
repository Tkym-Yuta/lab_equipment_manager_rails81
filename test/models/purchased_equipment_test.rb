require "test_helper"

class PurchasedEquipmentTest < ActiveSupport::TestCase
  test "実購入額が承認額を超えても有効" do
    create_budget
    request = create_request
    request.approve!(amount: 1_000)
    purchase = PurchasedEquipment.new(purchase_request: request,
                                      actual_amount: 2_000, purchased_on: Date.current)
    assert purchase.valid?
  end

  test "購入日が未来なら無効で数量は申請から取得" do
    request = create_request(quantity: 3)
    purchase = PurchasedEquipment.new(purchase_request: request,
                                      actual_amount: 1_000, purchased_on: Date.tomorrow)
    assert_not purchase.valid?
    purchase.purchased_on = Date.current
    assert purchase.valid?
    assert_equal 3, purchase.quantity
  end
end
