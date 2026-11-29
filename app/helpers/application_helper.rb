module ApplicationHelper
  STATUS_LABELS = {
    "submitted" => "申請済み", "approved" => "承認済み",
    "rejected" => "却下", "purchased" => "購入済み", "canceled" => "購入中止"
  }.freeze

  def yen(value)
    value.nil? ? "—" : "#{number_with_delimiter(value)}円"
  end

  # ページごとの完全なタイトルを返す                            # コメント行
  def full_title(page_title = "")                       # メソッド定義とオプション引数
    base_title = "LAB EQUIP — 研究室 備品購入申請"
    if page_title.empty?                                # 論理値テスト
      base_title                                        # 暗黙の戻り値
    else
      "#{page_title} | #{base_title}"                   # 文字列の式展開
    end
  end
end
