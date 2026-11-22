# 研究室 備品購入・予算管理アプリ（Rails 8.1）

Money Forward インターン課題の基本設計書 v2.1（`DESIGN_v2_1.md`）に基づいて実装した、Rails + MySQLのサンプルアプリケーション一式です。**サービスクラスは使わず、Controller + Model + ERBで構成**しています。

## 対応範囲

- Rails Tutorial方式：`has_secure_password`、`SessionsController`、`SessionsHelper`、Cookieベースの`session`、管理者認可
- 5モデル：`User`、`Equipment`、`Budget`、`PurchaseRequest`、`PurchasedEquipment`
- 5状態：申請済み（0）、承認済み（1）、却下（2）、購入済み（3）、購入中止（4）
- 15画面：ログイン／有効備品一覧／購入申請／申請一覧／申請詳細／購入履歴／ユーザー登録／備品マスタ一覧・登録・編集／予算一覧・登録・編集／ユーザー登録完了／ユーザー一覧
- 管理者操作：初回承認／却下／購入確定／購入中止
- 確定済みの仕様：**参考単価変更で状態遷移しない**、当初承認額を保持、実購入額と年度予算が超過しても購入実績を記録して警告する、承認時だけ予算不足を拒否
- MySQLの外部キー、ユニークインデックス、金額・状態・状態別承認情報のCHECK制約
- Rails標準のMinitestモデルテスト・結合テスト

**未実装（設計上の予定）：** 申請理由（`reason`）は後日マイグレーションで追加。購入確定後の訂正、ユーザー編集、パスワード変更、在庫管理などもMVP対象外です。

## 推奨環境

- Ruby **3.2以上**（`.ruby-version`は一例として3.3.8）
- Rails **8.1系**（Gemfileは 8.1.4.1 以上・8.2未満）
- MySQL **8.0.16以上**（CHECK制約を使うため。MySQL 8.4も可）
- Bundler、MySQLクライアント・開発用ヘッダー（mysql2のビルドに必要）

### Gemfile

Rails Tutorialで使う**bcrypt**、**Minitest**（Rails標準）、**Faker**、**minitest-reporters**を優先。Rails 8.1の環境に合わせて `mysql2`、Puma、Propshaft、Bootsnapも追加しています。古い `bootstrap-sass` や Rails 8.1 の互換性を確認していない古いGemは導入していません。画面CSSは標準のCSSを使用します。

**重要：** 提供環境からRubyGemsへ接続できず、`bundle install`、MySQLを使うマイグレーション、実際のRailsテストは**未実行**です。Rubyソースの構文チェックは実施しました。`Gemfile.lock`、`db/schema.rb`は推測で生成せず、以下のセットアップで**実環境から生成**してください。初回起動後に動作確認が必要です。

## 新しいディレクトリで試す手順

```bash
# ZIPを展開したディレクトリへ
cd lab_equipment_manager_rails81

ruby -v
bundle -v
bundle install

# 既に作成済みのMySQLユーザー lab_app のパスワードを対話入力
read -s LAB_DB_PASSWORD
export LAB_DB_PASSWORD

# 開発用・テスト用DBが既にある場合も、スキーマを適用
bin/rails db:prepare
bin/rails db:migrate:status
bin/rails routes

# 最初の管理者を登録（画面から最初の管理者は作れない）
bin/rails runner script/create_admin.rb

# 起動
bin/rails server
```

開くURL： <http://localhost:3000>

DB名は `lab_equipment_manager_development` / `lab_equipment_manager_test`。接続ユーザーは `lab_app`。`config/database.yml` はパスワードを環境変数から読みます。`read -s` で入力したパスワードは画面に表示されず、Gitにも記録されません（VS Codeの新しいターミナルでは再設定が必要なことがあります）。

### 現在のRailsプロジェクトへ反映する場合（重要）

すでに `rails new` で作成したプロジェクトがあるなら、**プロジェクト全体を無確認で上書きしないでください**。Gemfile・設定・既存マイグレーションにローカル固有の変更があり得ます。

1. まず既存プロジェクトをGitコミットしてバックアップします。
2. ZIPの `app/`、`test/`、`config/routes.rb` などの差分を確認して取り込みます。
3. 既存マイグレーションとZIP内の `db/migrate/` は**どちらか一組に統一**します。両方を残すと同一テーブル作成が重複します。
4. `config/database.yml` の接続先や環境変数名を確認します。
5. 旧DBにデータがない場合に限り、下記のリセットを実施します。

```bash
# 注意！development DBを削除して作り直します。必ず接続先とデータの有無を確認すること。
bin/rails db:migrate:reset
RAILS_ENV=test bin/rails db:prepare
```

**共有DB、本番DB、保存が必要なデータがあるDBではリセットしないでください。** 既に存在するマイグレーションがGitで共有済みなら変更用マイグレーションを追加してください。

## テスト

```bash
RAILS_ENV=test bin/rails db:prepare
bin/rails test
bin/rails test test/models/purchase_request_test.rb
bin/rails test test/integration/purchasing_flow_test.rb
```

モデルテストは金額・状態遷移・予算超過、結合テストはログイン、管理者認可、申請→承認→超過購入確定などを確認します。**同時接続の厳密な検証**は別途、MySQLで実接続を複数用いたテストが必要です（`TESTING_CHECKLIST.md`参照）。

## 設計上の重要な注意点

- **予算残額** = 年間予算額 − 未購入承認額の合計 − 購入済み実購入額の合計。残額がマイナスでも有効な値です。
- **新規承認**では、対象年度Budget行をロックし、残額が負または承認予定額が残額を超える場合は拒否します。
- **購入確定**ではBudgetと申請をロックし、購入記録作成と状態変更を同一トランザクションにまとめます。他の管理者が表示後に予算を変更していても、その変化のみを理由に再確認しません。
- 購入確定後はその操作時点の予算残額で超過警告を出しますが、その後にさらに予算が変わることはあります。
- `unit_price_at_approval`は承認時の現在参考単価のスナップショットです。初回承認後に変更しません。
- `purchased_equipments.quantity` / `equipment_id` はありません。申請を経由して取得します。
- ユーザー登録は管理者が行います。初期パスワードは成功POSTレスポンスにのみ表示し、Flash/セッション/DBへ平文を保存しません。本人への伝達方法は運用で決める必要があります。
- データ整合性とサーバー側の認可が優先。ブラウザJSの金額試算は参考値です。
- **実運用前**にはパスワード再設定、監査ログ、購入訂正、バックアップ、運用権限、セキュリティレビューが必要です。

## フォルダ構成

```text
app/models/           5モデル＋ApplicationRecord
app/controllers/      共通Controller＋admin名前空間
app/helpers/          SessionsHelper、表示用ヘルパー
app/views/            15画面、共通・状態別partial
app/assets/           CSSと入力中の試算用JS（保存判定には使わない）
config/routes.rb      RESTful routes＋管理者の4つのmember PATCH
db/migrate/           5マイグレーション
script/create_admin.rb 対話式初期管理者作成
test/                 Minitestモデル・結合テスト
DESIGN_v2_1.md        基準設計書
TESTING_CHECKLIST.md  手動・並行検証のチェックリスト
```
