require "test_helper"

class AdminEquipmentTest < ActionDispatch::IntegrationTest
  def setup
    @admin = users(:michael)
    @member = users(:inactive)

    @active_equipment = Equipment.create!(
      name: "統合テスト用モニター",
      unit_price: 10000,
      active: true
    )

    @inactive_equipment = Equipment.create!(
      name: "統合テスト用キーボード",
      unit_price: 3000,
      active: false
    )
  end

  test "admin can view active and inactive equipment" do
    log_in_as(@admin)
    assert is_logged_in?

    get admin_equipment_index_path
    assert_response :success

    # 有効な備品が、単価・状態とともに表示される
    assert_equipment_row(
      @active_equipment,
      price: "10,000円",
      status: "有効"
    )

    # 無効な備品も管理者一覧には表示される
    assert_equipment_row(
      @inactive_equipment,
      price: "3,000円",
      status: "無効"
    )

    # 登録・編集画面へのリンク
    assert_select "a[href=?]",
                  new_admin_equipment_path,
                  text: "新規備品登録"

    assert_select "a[href=?]",
                  edit_admin_equipment_path(@active_equipment),
                  text: "編集"
  end

  test "admin can register equipment" do
    log_in_as(@admin)
    assert is_logged_in?

    get new_admin_equipment_path
    assert_response :success

    assert_difference "Equipment.count", 1 do
      post admin_equipment_index_path, params: {
        equipment: {
          name: "統合テスト用マウス",
          unit_price: "1500"
        }
      }
    end

    assert_redirected_to admin_equipment_index_path

    equipment = Equipment.find_by!(name: "統合テスト用マウス")
    assert_equal 1500, equipment.unit_price
    assert equipment.active?
  end

  test "invalid equipment is not registered" do
    log_in_as(@admin)
    assert is_logged_in?

    assert_no_difference "Equipment.count" do
      post admin_equipment_index_path, params: {
        equipment: {
          name: "",
          unit_price: "abc"
        }
      }
    end

    assert_response :unprocessable_entity
    assert_select "#error_explanation"
  end

  test "equipment with duplicate name is not registered" do
    log_in_as(@admin)
    assert is_logged_in?

    assert_no_difference "Equipment.count" do
      post admin_equipment_index_path, params: {
        equipment: {
          name: @active_equipment.name,
          unit_price: "500"
        }
      }
    end

    assert_response :unprocessable_entity
    assert_select "#error_explanation"
  end

  test "admin can edit price and active status but not name" do
    log_in_as(@admin)
    assert is_logged_in?

    get edit_admin_equipment_path(@active_equipment)
    assert_response :success

    original_name = @active_equipment.name

    patch admin_equipment_path(@active_equipment), params: {
      equipment: {
        name: "変更してはいけない名前",
        unit_price: "12000",
        active: "0"
      }
    }

    assert_redirected_to admin_equipment_index_path

    @active_equipment.reload

    assert_equal original_name, @active_equipment.name
    assert_equal 12000, @active_equipment.unit_price
    assert_not @active_equipment.active?
  end

  test "invalid price does not update equipment" do
    log_in_as(@admin)
    assert is_logged_in?

    original_price = @active_equipment.unit_price

    patch admin_equipment_path(@active_equipment), params: {
      equipment: {
        unit_price: "-1",
        active: "1"
      }
    }

    assert_response :unprocessable_entity
    assert_select "#error_explanation"
    assert_equal original_price, @active_equipment.reload.unit_price
  end

  test "not logged in user cannot access equipment management" do
    get admin_equipment_index_path
    assert_redirected_to login_path

    get new_admin_equipment_path
    assert_redirected_to login_path

    get edit_admin_equipment_path(@active_equipment)
    assert_redirected_to login_path

    assert_no_difference "Equipment.count" do
      post admin_equipment_index_path, params: {
        equipment: {
          name: "未ログインによる登録",
          unit_price: "1000"
        }
      }
    end
    assert_redirected_to login_path

    original_price = @active_equipment.unit_price

    patch admin_equipment_path(@active_equipment), params: {
      equipment: { unit_price: "2000", active: "1" }
    }

    assert_redirected_to login_path
    assert_equal original_price, @active_equipment.reload.unit_price
  end

  test "member cannot access equipment management" do
    log_in_as(@member)
    assert is_logged_in?

    get admin_equipment_index_path
    assert_redirected_to root_path

    get new_admin_equipment_path
    assert_redirected_to root_path

    get edit_admin_equipment_path(@active_equipment)
    assert_redirected_to root_path

    assert_no_difference "Equipment.count" do
      post admin_equipment_index_path, params: {
        equipment: {
          name: "メンバーによる登録",
          unit_price: "1000"
        }
      }
    end
    assert_redirected_to root_path

    original_price = @active_equipment.unit_price

    patch admin_equipment_path(@active_equipment), params: {
      equipment: { unit_price: "2000", active: "1" }
    }

    assert_redirected_to root_path
    assert_equal original_price, @active_equipment.reload.unit_price
  end

  private

  def assert_equipment_row(equipment, price:, status:)
    row = css_select("tbody tr").find do |tr|
      cells = tr.css("td").map { |td| td.text.strip }

      cells[0] == equipment.name &&
        cells[1] == price &&
        cells[2] == status
    end

    assert_not_nil row, "#{equipment.name} の情報が一覧に表示されていません"
  end
end
