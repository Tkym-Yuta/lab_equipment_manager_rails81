# 開発環境以外では、このサンプルデータを作成しない
unless Rails.env.development?
  abort "このseedsは開発環境専用です。"
end

# パスワードはコードに書かず、環境変数から受け取る。
# データ作成前に確認し、途中まで作成されることを防ぐ。
admin_password = ENV.fetch("LAB_SEED_ADMIN_PASSWORD")
member_password = ENV.fetch("LAB_SEED_MEMBER_PASSWORD")

if admin_password.empty? || member_password.empty?
  abort "seed用パスワードに空文字は使用できません。"
end

# 現在の会計年度と、その前後の年度
current_year = Budget.fiscal_year_for
previous_year = current_year - 1
next_year = current_year + 1

now = Time.current

# 前年度の承認日時と購入日。
# 6月は、その年の4月に始まる会計年度に含まれる。
previous_approved_at = Time.zone.local(previous_year, 6, 1, 12)
previous_purchased_on = Date.new(previous_year, 6, 2)

created_requests = 0
skipped_requests = 0

ApplicationRecord.transaction do
  # ------------------------------
  # 1. ユーザー
  # ------------------------------

  admin = User.find_or_create_by!(email: "admin@example.test") do |user|
    user.name = "開発用管理者"
    user.admin = true
    user.password = admin_password
    user.password_confirmation = admin_password
  end

  members = 20.times.map do |n|
    number = n + 1
    email = format("member-%02d@example.test", number)

    User.find_or_create_by!(email: email) do |user|
      user.name = "利用者#{number}"
      user.admin = false
      user.password = member_password
      user.password_confirmation = member_password
    end
  end

  # ------------------------------
  # 2. 備品
  # ------------------------------

  equipment_data = [
    { name: "モニター",             unit_price: 25_000, active: true },
    { name: "キーボード",           unit_price: 8_000,  active: true },
    { name: "マウス",               unit_price: 3_000,  active: true },
    { name: "USBハブ",              unit_price: 4_000,  active: true },
    { name: "LANケーブル",          unit_price: 1_000,  active: true },
    { name: "ノートPCスタンド",     unit_price: 5_000,  active: true },
    { name: "ウェブカメラ",         unit_price: 7_000,  active: true },
    { name: "ヘッドセット",         unit_price: 6_000,  active: true },
    { name: "マイク",               unit_price: 9_000,  active: true },
    { name: "スピーカー",           unit_price: 8_000,  active: true },
    { name: "電源タップ",           unit_price: 2_000,  active: true },
    { name: "HDMIケーブル",         unit_price: 2_000,  active: true },
    { name: "ディスプレイケーブル", unit_price: 3_000,  active: true },
    { name: "外付けSSD",            unit_price: 15_000, active: true },
    { name: "USBメモリ",            unit_price: 2_000,  active: true },
    { name: "マウスパッド",         unit_price: 1_000,  active: true },
    { name: "机上ライト",           unit_price: 4_000,  active: true },
    { name: "ホワイトボード",       unit_price: 12_000, active: true },
    { name: "ホワイトボードマーカー", unit_price: 1_000, active: true },
    { name: "ホワイトボード用消し具", unit_price: 500,   active: true },
    { name: "ノート",               unit_price: 500,    active: true },
    { name: "ボールペン",           unit_price: 300,    active: true },
    { name: "ファイル",             unit_price: 800,    active: true },
    { name: "プリンター用紙",       unit_price: 2_000,  active: true },
    { name: "延長コード",           unit_price: 2_000,  active: true },
    { name: "変換アダプター",       unit_price: 3_000,  active: true },
    { name: "旧型モニター",         unit_price: 15_000, active: false }
  ]

  equipments = equipment_data.each_with_object({}) do |attributes, result|
    equipment = Equipment.find_or_create_by!(name: attributes[:name]) do |item|
      item.unit_price = attributes[:unit_price]
      item.active = attributes[:active]
    end

    result[attributes[:name]] = equipment
  end

  # ------------------------------
  # 3. 年度予算
  # ------------------------------

  current_budget = Budget.find_or_create_by!(fiscal_year: current_year) do |budget|
    budget.amount = 400_000
  end

  previous_budget = Budget.find_or_create_by!(fiscal_year: previous_year) do |budget|
    budget.amount = 30_000
  end

  Budget.find_or_create_by!(fiscal_year: next_year) do |budget|
    budget.amount = 600_000
  end

  # ------------------------------
  # 4. 申請作成用の処理
  # ------------------------------
  #
  # 同じ「申請者・備品・数量」の申請がすでにある場合は、
  # 既存の申請を変更せず、追加もしない。
  #
  # この組み合わせはDB上の一意キーではないため、
  # 発表用の簡易的な再実行対策。
  # seedを複数プロセスで同時実行しないこと。

  create_sample_request = lambda do |user:, equipment:, quantity:, status:,
                                      budget: nil, approved_amount: nil,
                                      approved_at: nil, actual_amount: nil,
                                      purchased_on: nil|
    existing_request = PurchaseRequest.find_by(
      user_id: user.id,
      equipment_id: equipment.id,
      quantity: quantity
    )

    if existing_request
      skipped_requests += 1
      next
    end

    attributes = {
      user: user,
      equipment: equipment,
      quantity: quantity,
      status: status
    }

    if %i[approved purchased canceled].include?(status)
      attributes.merge!(
        budget: budget,
        approved_amount: approved_amount,
        approved_at: approved_at,
        unit_price_at_approval: equipment.unit_price
      )
    end

    purchase_request = PurchaseRequest.create!(attributes)

    if status == :purchased
      PurchasedEquipment.create!(
        purchase_request: purchase_request,
        actual_amount: actual_amount,
        purchased_on: purchased_on
      )
    end

    created_requests += 1
  end

  # ------------------------------
  # 5. 申請済み：26件
  # ------------------------------
  #
  # member-01でログインすると、申請一覧で2ページを確認できる。
  # 「要対応」でも2ページになる。

  active_names = equipment_data
    .select { |attributes| attributes[:active] }
    .map { |attributes| attributes[:name] }

  active_names.each do |name|
    create_sample_request.call(
      user: members[0],
      equipment: equipments.fetch(name),
      quantity: 1,
      status: :submitted
    )
  end

  # ------------------------------
  # 6. 承認済み：4件
  # ------------------------------

  approved_samples = [
    { name: "モニター",   quantity: 2, amount: 60_000 },
    { name: "キーボード", quantity: 2, amount: 18_000 },
    { name: "マウス",     quantity: 2, amount: 8_000 },
    { name: "USBハブ",    quantity: 2, amount: 10_000 }
  ]

  approved_samples.each do |sample|
    create_sample_request.call(
      user: members[1],
      equipment: equipments.fetch(sample[:name]),
      quantity: sample[:quantity],
      status: :approved,
      budget: current_budget,
      approved_amount: sample[:amount],
      approved_at: now
    )
  end

  # ------------------------------
  # 7. 購入済み：4件
  # ------------------------------
  #
  # 最後の1件は前年度の予算に計上する。
  # 前年度の予算30,000円に対して45,000円の購入実績を作るため、
  # 新規データだけなら前年度の予算超過は15,000円になる。

  purchased_samples = [
    {
      name: "モニター",
      quantity: 1,
      budget: current_budget,
      approved_amount: 30_000,
      approved_at: now,
      actual_amount: 32_000,
      purchased_on: Date.current
    },
    {
      name: "キーボード",
      quantity: 1,
      budget: current_budget,
      approved_amount: 8_000,
      approved_at: now,
      actual_amount: 7_500,
      purchased_on: Date.current
    },
    {
      name: "マウス",
      quantity: 1,
      budget: current_budget,
      approved_amount: 3_000,
      approved_at: now,
      actual_amount: 3_500,
      purchased_on: Date.current
    },
    {
      name: "モニター",
      quantity: 2,
      budget: previous_budget,
      approved_amount: 35_000,
      approved_at: previous_approved_at,
      actual_amount: 45_000,
      purchased_on: previous_purchased_on
    }
  ]

  purchased_samples.each_with_index do |sample, index|
    # 同じユーザー・備品・数量が重ならないようにする。
    user = index == 3 ? admin : members[2]

    create_sample_request.call(
      user: user,
      equipment: equipments.fetch(sample[:name]),
      quantity: sample[:quantity],
      status: :purchased,
      budget: sample[:budget],
      approved_amount: sample[:approved_amount],
      approved_at: sample[:approved_at],
      actual_amount: sample[:actual_amount],
      purchased_on: sample[:purchased_on]
    )
  end

  # ------------------------------
  # 8. 却下：2件
  # ------------------------------

  [ "モニター", "キーボード" ].each do |name|
    create_sample_request.call(
      user: members[3],
      equipment: equipments.fetch(name),
      quantity: 1,
      status: :rejected
    )
  end

  # ------------------------------
  # 9. 購入中止：2件
  # ------------------------------

  canceled_samples = [
    { name: "マウス", amount: 3_000 },
    { name: "USBハブ", amount: 4_000 }
  ]

  canceled_samples.each do |sample|
    create_sample_request.call(
      user: members[3],
      equipment: equipments.fetch(sample[:name]),
      quantity: 1,
      status: :canceled,
      budget: current_budget,
      approved_amount: sample[:amount],
      approved_at: now
    )
  end
end

puts "開発用サンプルデータの作成が完了しました。"
puts "今回追加した申請: #{created_requests}件"
puts "既存データがあるためスキップした申請: #{skipped_requests}件"
puts "管理者: admin@example.test"
puts "ページネーション確認用メンバー: member-01@example.test"
