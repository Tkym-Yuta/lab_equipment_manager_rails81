# 研究室備品購入・予算管理アプリ

研究室の備品購入申請から承認、購入結果の記録までを管理するWebアプリケーションです。

## アプリケーションの概要

### 解決する課題

研究室の備品購入をチャットや表計算で管理すると、申請状況や予算残額、購入結果を確認するために、複数の場所を確認する必要があります。

このアプリでは、購入申請・承認・予算・購入履歴を関連付けて管理し、情報を確認しやすくすることを目指します。

### 対象ユーザーと利用場面

- **一般メンバー**：登録済みの備品から購入を申請し、自分の申請状況を確認する。
- **管理者**：申請を確認して承認・却下し、購入結果や年度予算を管理する。

購入履歴は全員が確認できます。なお、このアプリは在庫管理を行うものではなく、アプリで購入確定した記録を購入履歴として表示します。

### 提供価値

- 申請から購入結果までの流れを追いやすくする。
- 年度予算の確保額・購入済み金額・残額を確認しやすくする。
- 承認額と実購入額を区別し、差額を確認できるようにする。

## 公開URL

公開予定です。

ログインの際に、使用。

| 役割 | メールアドレス | パスワード |
| --- | --- | --- |
| 管理者 | `admin@example.test` | `password` |
| メンバー | `member-01@example.test` | `password` |

## 開発環境

- Ruby 3.2.10
- Rails 8.1.4.1
- MySQL 26.10.0（Homebrew）

## セットアップ方法

以下はローカルの開発環境で動作させるための手順です。

### 1. リポジトリを取得

```bash
git clone <リポジトリURL>
cd <リポジトリのディレクトリ名>
```

`<リポジトリURL>` と `<リポジトリのディレクトリ名>` は実際の値に置き換えてください。

### 2. 依存ライブラリをインストール

```bash
bundle install
```

MySQLを起動しておいてください。`mysql2` のインストールには、環境に応じてMySQLのクライアントライブラリが必要です。

### 3. MySQLのユーザーとデータベースを準備

開発環境とテスト環境では、MySQLユーザー `lab_app` を使用します。

MySQLに管理権限を持つユーザーでログインし、例えば次のように準備します。

```sql
CREATE DATABASE IF NOT EXISTS lab_equipment_manager_development
  CHARACTER SET utf8mb4;

CREATE DATABASE IF NOT EXISTS lab_equipment_manager_test
  CHARACTER SET utf8mb4;

CREATE USER 'lab_app'@'localhost' IDENTIFIED BY '設定するパスワード';

GRANT ALL PRIVILEGES ON lab_equipment_manager_development.*
  TO 'lab_app'@'localhost';

GRANT ALL PRIVILEGES ON lab_equipment_manager_test.*
  TO 'lab_app'@'localhost';
```

`lab_app` がすでに存在する場合は、`CREATE USER` を再実行せず、既存ユーザーの設定と権限を確認してください。

パスワードは各自で設定し、リポジトリに記載・コミットしないでください。

### 4. 環境変数を設定

Railsを起動するターミナルで、DB接続用パスワードを環境変数に設定します。

```bash
read -rs LAB_DB_PASSWORD
echo
export LAB_DB_PASSWORD
```

入力した文字は画面に表示されません。手順3で設定したパスワードを入力してください。

続けて、開発用seedで作成する管理者・メンバーのパスワードを設定します。

```bash
read -rs LAB_SEED_ADMIN_PASSWORD
echo
export LAB_SEED_ADMIN_PASSWORD

read -rs LAB_SEED_MEMBER_PASSWORD
echo
export LAB_SEED_MEMBER_PASSWORD
```

これらの環境変数は、設定したターミナルで有効です。新しいターミナルで作業する場合は、再設定してください。

### 5. マイグレーションと初期データの登録

```bash
bin/rails db:migrate
bin/rails db:seed
```

`db:seed` は開発環境用です。seedの内容や、既存データがある場合の動作を確認してから実行してください。

## アプリケーションの実行方法

環境変数を設定したターミナルで、次を実行します。

```bash
bin/rails server
```

ブラウザで以下を開きます。

http://localhost:3000

### 開発用アカウント

seedを実行すると、開発用のアカウントを利用できます。

| 役割 | メールアドレス | パスワード |
| --- | --- | --- |
| 管理者 | `admin@example.test` | seed実行時に設定した `LAB_SEED_ADMIN_PASSWORD` |
| メンバー | `member-01@example.test` | seed実行時に設定した `LAB_SEED_MEMBER_PASSWORD` |

これらはローカル開発用のアカウントです。公開環境で使用するアカウントについては、公開方法を決めたうえで別途案内します。

**注意：** 既存のユーザーがいる状態でseedを再実行しても、設定した環境変数の値にパスワードが更新されるとは限りません。

## 詳細資料

要件定義、業務ルール、設計判断、テスト、スコープなどの詳細は、今後 `docs` フォルダにまとめる予定です。

生成AIの利用記録は `AI_USAGE.md` にまとめる予定です。