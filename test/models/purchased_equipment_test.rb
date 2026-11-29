require "test_helper"

class PurchasedEquipmentTest < ActiveSupport::TestCase
  def setup
    travel_to Time.zone.local(2031, 6, 1, 12)

    @user = users(:michael)

    @equipment = Equipment.create!(
      name: "購入記録テスト備品#{SecureRandom.hex(4)}",
      unit_price: 1_000,
      active: true
    )

    @request = PurchaseRequest.create!(
      user: @user,
      equipment: @equipment,
      quantity: 3
    )
  end

  def teardown
    travel_back
  end

  test "実購入額は0以上で上限以下の整数" do
    [ "0", "1", "2147483647" ].each do |amount|
      purchase = new_purchase(actual_amount: amount)

      assert purchase.valid?,
             "#{amount}は有効であるべきです: #{purchase.errors.full_messages}"
    end

    [ "", "-1", "1.5", "1e3", "2147483648" ].each do |amount|
      purchase = new_purchase(actual_amount: amount)

      assert_not purchase.valid?,
                 "#{amount.inspect}は無効であるべきです"

      assert purchase.errors[:actual_amount].any?
    end
  end

  test "購入日が今日なら有効" do
    purchase = new_purchase(purchased_on: Date.current)

    assert purchase.valid?, purchase.errors.full_messages.join("、")
  end

  test "購入日が未来なら無効" do
    purchase = new_purchase(purchased_on: Date.tomorrow)

    assert_not purchase.valid?
    assert purchase.errors[:purchased_on].any?
  end

  test "購入日が空欄なら無効" do
    purchase = new_purchase(purchased_on: nil)

    assert_not purchase.valid?
    assert purchase.errors[:purchased_on].any?
  end

  test "購入数量は申請の数量を参照する" do
    purchase = new_purchase

    assert_equal 3, purchase.quantity
  end

  private

  def new_purchase(actual_amount: "1000", purchased_on: Date.current)
    PurchasedEquipment.new(
      purchase_request: @request,
      actual_amount: actual_amount,
      purchased_on: purchased_on
    )
  end
end
