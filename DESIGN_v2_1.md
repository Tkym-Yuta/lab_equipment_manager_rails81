# 備品購入・予算管理アプリ — 要件定義・基本設計書（改訂版）

> **Money Forward 長期インターンシップ 開発課題**  
> **改訂日：2026年11月22日**  
> **版：v2.1（5状態のDB値再整理／承認情報制約強化／カラム・数量の正規化）**  
> **ステータス：基本設計確定・Rails/MySQL初期環境構築済み／旧5モデルのマイグレーション実行済み。新定義へ修正後に開発DBを再作成予定**  
> **用途：Notionへのインポート、実装の基準、コードレビュー、成果発表**

## 0. 本書の位置づけと変更要約

### 0.1 記載区分

- **確定**：対話の中で決定した要件・ルール。実装・テストの受け入れ基準とする。
- **実装方針**：要件を実現するためのRails設計。実装上の検証により調整可能。
- **MVP対象外**：実現したいが、今回の初期実装には含めない機能。
- **実装時確認**：まだ実コード・実DBで検証していない点。仕様変更とは区別する。
- 本書は**設計書**である。各機能の実装・動作確認・テストが済んだことを意味しない。
- Mermaid図はNotionのMermaid対応コードブロックに貼り付けて利用できる。Notionの通常のMarkdownインポートではコードとして取り込まれる場合がある。

### 0.2 2026年11月22日改訂の主要変更（v2.0からv2.1への追加変更を含む）

| 対象 | 従来の設計 | 改訂後（確定） |
|---|---|---|
| 申請状態 | 6状態 | **5状態**。`price_reconfirmation_pending`を廃止 |
| マスタ単価の変更 | 承認済み申請を再確定待ちへ自動変更 | **状態・承認額は変更しない**。マスタ単価は参考価格 |
| 手動で再確定待ちに変更 | あり | **廃止** |
| `reconfirm` | 再確定待ち申請の再承認 | **廃止** |
| 承認額超過の購入 | 再確定待ち→再確定→購入確定 | **承認額は保持**し、実購入額をそのまま記録。差額を警告 |
| 年度予算を超えた実購入 | 購入確定を拒否 | **購入実績を記録**し、超過額を警告 |
| 年度予算の減額 | 既確保＋支出を下回れない | **減額可能**。超過する場合は警告 |
| 画面を開いてから予算変動 | 最新情報を確認し必要なら再操作 | **予算変動のみでは再操作不要**。最新情報で購入を記録し超過を通知 |
| 購入後の訂正 | 未定 | **MVP対象外**。将来の追加機能 |
| 利用者画面 | 14画面 | **15画面**。管理者向けユーザー一覧を追加 |
| 認証 | 検討中 | **Rails Tutorial方式＋`has_secure_password`＋セッション** |
| 業務処理配置 | Model/Serviceで検討 | **Controller＋Model**。サービスクラスを使わない |
| `status`のDB整数値 | 旧6状態の番号を残す（0,1,3,4,5） | **0〜4の連番へ統一**。データがない開発DBを再作成する |
| 状態別の承認情報 | NULL整合性を業務処理中心に検証 | **DBのCHECK制約も追加**。未承認・却下は全NULL、承認済み以降は全NOT NULL |
| 承認時参考単価カラム | `last_approved_unit_price` | **`unit_price_at_approval`に改名**。初回承認時のスナップショット |
| 購入数量の保存 | 申請と購入記録の両方に数量 | **`PurchasedEquipment.quantity`を削除**。数量は`PurchaseRequest.quantity`から参照 |
| 申請理由 | 後続実装 | **後続実装のまま**。今回のDB再作成には含めない |

---

# 1. プロジェクト概要

## 1.1 業務背景

研究室では、備品の購入希望をSlack・Googleフォームなどで収集し、スプレッドシートへ集約して担当者が確認・購入する運用がある。購入済み備品は秘書が管理している。

課題として、自由記述の申請内容の確認、後追いの連絡、申請・承認・購入実績を横断した参照に手間が生じ得る。本アプリはこれらの業務を学習課題として一元化する。**既存の備品管理制度が存在しないと主張するものではない。**

## 1.2 目的

1. 登録済み備品から、研究室メンバーが継続的に購入申請できる。
2. 管理者が申請を一覧で比較し、承認・却下・購入中止・購入実績の確定を行える。
3. 初回承認時に年度予算から承認額を確保し、購入時にはその確保を実支出に置き換える。
4. **承認時の金額と実際の購入額を両方残し、差額および年度予算超過を可視化する。**
5. 申請と購入履歴をひも付け、全員が購入済み備品を閲覧できる。
6. Rails Tutorialで学んだMVC、認証、RESTful Routing、テスト等を実装に活用する。

## 1.3 技術・開発範囲

| 項目 | 内容 |
|---|---|
| 開発 | 個人開発のMVP。実装期間の目安は約2週間 |
| Web | Ruby on Rails 8系、ERB、Rails標準のルーティング・フォーム・パーシャル |
| データベース | MySQL、Active Record、マイグレーション |
| 認証 | Rails Tutorial方式。`has_secure_password`、`SessionsController`、`SessionsHelper`、`session` |
| 認可 | `before_action`、管理者用`Admin::BaseController`、本人の申請へのスコープ制限 |
| 業務処理 | **Controller＋Modelのみ**。状態変更と予算処理はモデルメソッドへ集約 |
| テスト | Rails標準のMinitest、モデルテスト、結合テスト、重要経路の同時実行テスト |
| ソース管理 | Git、GitHub Privateリポジトリ、機能ブランチ、Pull Requestでレビュー |
| 組織 | 単一研究室。カテゴリ・複数組織・多段階承認なし |

### MVP対象外

- 実際の発注・支払い・決済・配送、外部ECサイト連携。
- 備品の在庫数量保証、貸出、返却、廃棄、資産管理台帳としての完全性。
- 複数研究室、複数カテゴリ、複数承認段階、通知機能。
- 既存備品・購入履歴の一括インポート。
- 購入確定後の取消・金額や日付の訂正、監査ログの完全な保持。
- メンバーによるアカウント作成、ユーザー削除・編集、セルフサービスのパスワード再設定。
- 申請内容の編集・削除、分割購入、却下・中止理由の登録。

**後続で実装する要件：** 申請理由（`reason`）は要件として保持するが、ユーザーの方針により後続マイグレーションと画面更新で追加する。現時点のマイグレーションには含めない。MVPの実装順序において後回しにするもので、要件から削除したわけではない。

---

# 2. 利用者・認証・権限

## 2.1 ロール

- **一般メンバー**：ログイン、利用可能備品の閲覧・申請、自分の申請の閲覧、購入履歴閲覧。
- **管理者**：一般メンバーの全操作＋全申請閲覧・状態変更、ユーザー登録・一覧、備品マスタ管理、年度予算管理。
- 管理者は自身の申請を承認してよい（確定）。承認者を別レコードに保存する機能は今回設けない。
- 以前の役割案に含まれていた独立した「承認者」ロールは、今回のMVPでは採用しない。`admin: boolean`の2ロール構成とする。

| 機能 | メンバー | 管理者 |
|---|:---:|:---:|
| ログイン／ログアウト | ○ | ○ |
| 有効備品の一覧・購入申請 | ○ | ○ |
| 自分の申請一覧・詳細 | ○ | ○ |
| 全申請一覧・詳細 | × | ○ |
| 初回承認・却下 | × | ○ |
| 購入確定・購入中止 | × | ○ |
| 購入済み備品・実購入額の閲覧 | ○ | ○ |
| ユーザー一覧・ユーザー登録 | × | ○ |
| 備品マスタ登録・単価／有効状態変更 | × | ○ |
| 年間予算一覧・登録・編集 | × | ○ |

## 2.2 認証

- `User`に`has_secure_password`を使い、`password_digest`にハッシュを保存する。平文パスワードは保存しない。
- `SessionsController`の`new`・`create`・`destroy`でログイン／ログアウトする。セッションは`session`を利用。
- `SessionsHelper`の`log_in`、`current_user`、`logged_in?`などを使用し、**`Current.user`ではなくRails Tutorial方式の`current_user`に統一**する。
- ログイン成功後はS02備品一覧。未ログイン時の保護対象ページはログイン画面へ誘導する。
- セッション固定化対策としてログイン成功時にセッションを更新し、ログアウト時はセッションを無効化する。CSRF対策、HTTPS、秘密情報をログへ出さないことを徹底する。
- `admin`はサーバー側で判定する。管理者用リンクを非表示にするだけでは認可にならない。

## 2.3 ユーザー登録と初期パスワード

- ユーザー登録は管理者のみ。入力は氏名・メールアドレス・ロール。
- 初期パスワードは`SecureRandom`で安全に生成し、`has_secure_password`でハッシュ化して保存する。
- 成功直後に`Admin::UsersController#create`がS14専用テンプレートを描画し、管理者に生成値を提示する。
- 平文パスワードをURL、`flash`、Cookieセッション、DBに残さない。レスポンスには`Cache-Control: no-store`を設定する。
- これは完全な「一度しか見られない」保証ではない。POST再送信やブラウザの履歴・端末の取り扱いに注意する。
- パスワード伝達方法・初回強制変更・再設定は将来の運用課題。今回のMVPの利用には管理者の安全な伝達手段が必要。
- **初期管理者は管理者画面から作れないため、初回のみRailsコンソール等から作成**する。認証情報をリポジトリにコミットしない。

---

# 3. 業務ルール

## 3.1 備品マスタ

- 備品マスタの属性は`name`、`unit_price`、`active`。
- `unit_price`は**現在の参考単価**であり、税込・送料別、0円以上の整数。必ずしも実購入価格ではない。
- 名称は有効・無効を問わず一意、MVPで名称の変更はしない。
- 無効な備品では**新規申請を作成できない**。既存申請の承認・却下・購入確定・購入中止は妨げない。
- **単価が変更されても、既存申請の状態・承認額・承認時参考単価を変更しない。** 単価変更による一括ステータス更新は不要。
- 新規申請時や承認画面で表示する参考金額は、その時点の`unit_price × quantity`。画面を開いてから単価が変わる場合があるため、サーバーで保存時に現在値を確認する。
- 単価変更・有効／無効変更はS10備品マスタ編集画面で行う。物理削除は行わない。

## 3.2 購入申請

- 1申請につき1種類の備品。数量は1以上の整数。
- 作成者・備品・数量は、提出後に変更しない。
- 提出時には予算にひも付けず、承認額も確保しない。予算未登録でも申請できる。
- 提出時のマスタ単価はスナップショット保存しない。承認前の参考金額は**現在の単価**で計算する。
- 申請理由は仕様上の予定項目。ただし追加は後続のマイグレーションで実装する。現時点のテーブル／フォームに存在しないことを実装進捗で明示する。
- メンバーは自分の申請のみ閲覧可能。管理者は全申請を閲覧可能。

## 3.3 初回承認

- `submitted`申請に対して管理者が承認額を決定する。
- 承認額は0円以上の整数（税込・送料込みの見込み総額）。**現在のマスタ単価×数量をフォームの初期値**とするが、管理者は任意の額に変更可能。
- 承認日時の属する会計年度（4月1日開始）を判断し、該当年度の`Budget`にひも付ける。
- 当該年度の予算が未登録なら承認不可。
- **初回承認によって予算残額がマイナスになる場合は承認を拒否する。** 既に残額がマイナスなら、新しい承認は通さない。
- 成功時に`budget_id`、`approved_amount`、`approved_at`、`unit_price_at_approval`を初めて設定し、`status=approved`へ移す。
- `approved_at`・`budget_id`・`approved_amount`・`unit_price_at_approval`は承認履歴のスナップショットとして保持し、その後のマスタ単価変更や購入確定でも上書きしない。
- 承認ボタンのみで確定。別途の承認確認チェックボックスは設けない。
- 承認後の残額はトランザクション内の**最新の集計結果**で判定する。画面上の残額は参考値にすぎない。

## 3.4 購入確定の位置づけ

- **購入確定は発注・支払いを行う命令ではなく、実際の購入結果をシステムに記録する操作**である。
- 対象は`approved`申請のみ。管理者が購入日、実購入額を入力する。
- 実購入額は税込・送料込みの**総額**、0円以上の整数。初期表示は`approved_amount`。
- 購入日は当日以前。任意の過去日付を入力できる（下限なし）。承認日との前後関係も現時点のMVPでは厳密に禁止しないが、実態に即した日付を入力する。
- **購入内容の確認チェックボックスを必須**とする。確認対象は「購入の事実、備品、数量、購入日、実購入額」であり、画面上の予算残額を将来にわたって固定するものではない。
- 購入確定成功時、申請を`purchased`に変更し、`PurchasedEquipment`を1件作成する。分割購入なし。
- 既に購入済みの申請の重複確定は拒否する。

### 承認額・年度予算の超過

- 実購入額が承認額を超えても、**承認額を上書きせず**、実購入額をそのまま記録する。
- `actual_amount - approved_amount`が正なら、「承認額超過」として金額を表示・警告する。
- 年度予算残額が購入確定後に負になっても、**購入確定を拒否しない**。実際に発生した購入記録の正確性を優先する。
- 年度予算を超える場合は「予算超過額」を明示する。承認額超過と年度予算超過を混同しない。
- 確認チェックのない購入確定、不正な日付・金額、対象申請の状態不正は拒否する。
- 購入確定時に以前の承認額の予算確保を外し、実購入額を当該年度の購入済み金額に計上する。
- **購入確定時の追加承認・再確定状態は設けない。** 管理者が超過を確認して購入実績を登録する。正式な追加承認履歴が必要な運用は将来の拡張とする。

## 3.5 購入確定画面を開いた後に他者が操作した場合

- 画面表示時の予算残額は、他管理者の承認・購入確定・予算変更により古くなり得る。
- サーバーでは**購入確定時に最新の状態と予算を読み直す**。
- **予算残額のみが変化した場合は再操作・再確認を求めない。** 購入情報と申請状態が妥当なら確定し、確定後の予算超過を通知する。
- 対象の申請自体が`approved`以外へ変わっていた場合は二重購入等を防ぐため拒否する。
- マスタ単価が変更されても既存承認の状態は変わらないため、**単価変更だけでは購入確定を拒否しない**。
- **購入確定時点での予算値**を計算し、操作後は一覧画面等に成功通知と対象年度の超過額を表示する。表示直後に他の操作があれば残額がさらに変わる点に注意する。

## 3.6 却下・購入中止

- `submitted → rejected`。承認前なので予算を確保しておらず、予算変動なし。
- `approved → canceled`。まだ購入していないため、確保中の`approved_amount`を予算計算対象から外す。
- `rejected`・`purchased`・`canceled`は終端状態。MVPでは復活・再編集・削除しない。
- 却下理由・購入中止理由の入力は追加機能。

## 3.7 年度予算

- 年度は4月1日から翌年3月31日。`fiscal_year=2026`は2026年4月1日〜2027年3月31日。
- 予算は年度ごとに総額1件。過去・現在・未来の年度を登録・編集できる。
- 購入の計上先は**購入日でなく初回承認年度（`budget_id`）**で固定する。年度をまたぐ購入でも変わらない。
- 予算額は0円以上の整数でなければならない。
- **管理者は、予算確保額＋購入済み金額を下回る予算額にも変更できる。** その場合は、変更前に警告を示し、変更後も予算超過として表示する。
- 年度予算変更は新しい承認の許可を意味しない。新規承認時は必ずその時点の残額を検証する。
- 年度予算の物理削除はMVPでは提供しない。

### 予算の3指標と残額

| 指標／UI表示名 | 計算式・意味 |
|---|---|
| **予算確保額（未購入分）** | 当該`Budget`にひも付く`approved`状態の申請の`approved_amount`合計 |
| **購入済み金額** | 当該`Budget`にひも付く`purchased`申請の購入記録`actual_amount`合計 |
| **予算残額** | `Budget.amount - 予算確保額 - 購入済み金額` |
| **予算超過額** | `max(0, -予算残額)` |
| **承認額超過額（申請単位）** | `max(0, PurchasedEquipment.actual_amount - PurchaseRequest.approved_amount)` |

**例：** 年度予算100,000円、承認済み未購入の申請20,000円、購入済みの実購入額85,000円なら、残額は**−5,000円**、予算超過額は**5,000円**。この残額は異常データではなく、実績を示す正式な計算結果である。

### 操作による予算残額の変化

- **初回承認**：`承認後の残額 = 直前の残額 - 新承認額`。結果が負なら拒否。
- **購入確定**：`購入後の残額 = 直前の残額 + 当該申請の承認額 - 実購入額`。負でも許可。
- **購入中止**：`中止後の残額 = 直前の残額 + 当該申請の承認額`。
- **予算額編集**：`編集後の残額 = 直前の残額 + (新しい予算額 - 以前の予算額)`。負でも許可。
- 値はDBの最新の整合した状態から計算する。**残額をDBに別カラムとして保持しない**方針。

### 予算超過が起きた後の承認

実購入額の超過や予算減額によって残額が負になった場合、新規の承認は拒否する。管理者は予算を増額するか、他の承認済み申請を購入中止にするなどして残額を回復させる。過去の購入記録を消して残額を合わせることはしない。

---

# 4. ユースケース一覧（稼働対象19件）

> 旧版のUC番号を可能な限り保持する。旧UC15「承認額の再確定」は**廃止**。新規のユーザー一覧をUC20として追加する。稼働対象は合計19件。

| ID | ユースケース | 利用者 | 主な画面 |
|---|---|---|---|
| UC01 | ログイン | 全員 | S01 |
| UC02 | ログアウト | 全員 | 共通ナビ |
| UC03 | ユーザー登録 | 管理者 | S07 → S14 |
| UC04 | 備品マスタ登録 | 管理者 | S09 |
| UC05 | 備品マスタ単価変更 | 管理者 | S10 |
| UC06 | 備品の有効化・無効化 | 管理者 | S10 |
| UC07 | 申請可能な備品の閲覧 | 全員 | S02 |
| UC08 | 年間予算登録 | 管理者 | S12 |
| UC09 | 年間予算編集（超過警告を含む） | 管理者 | S13 |
| UC10 | 購入申請 | 全員 | S03 |
| UC11 | 自分の申請一覧・詳細閲覧 | 全員 | S04・S05 |
| UC12 | 全申請一覧・詳細閲覧 | 管理者 | S04・S05 |
| UC13 | 初回承認 | 管理者 | S05 |
| UC14 | 却下 | 管理者 | S05 |
| UC16 | 購入中止 | 管理者 | S05 |
| UC17 | 購入確定（超過実績も記録） | 管理者 | S05 |
| UC18 | 年度予算閲覧 | 管理者 | S11・S05 |
| UC19 | 購入済み備品・実購入額閲覧 | 全員 | S06 |
| UC20 | ユーザー一覧閲覧 | 管理者 | S15 |

**廃止：** UC15「承認額の再確定」。`request_reconfirmation`と`reconfirm`は存在しない。購入確定時には承認額を書き換えない。

## 4.1 重要ユースケースの概要

### UC13 初回承認

- 前提：管理者ログイン済み、対象申請は`submitted`、承認予定年度の`Budget`が登録済み。
- 入力：承認額（初期値は参考単価×数量）。
- 成功：承認年度・承認日時・承認額・承認時参考単価を保存、`approved`へ。
- 失敗：予算未登録、予算不足、不正金額、他者処理済み等。申請詳細で説明。

### UC17 購入確定

- 前提：管理者ログイン済み、対象申請は`approved`。
- 入力：購入日、実購入額、事実確認チェック。
- 成功：1購入記録を作成、申請を`purchased`へ。**承認額・年度・承認時参考単価は保持**。予算残額が負でも許可し、超過額を表示。
- 失敗：状態不正、重複購入、無効な日付・金額、確認未チェック等。
- 競合：別管理者が予算を変更していても、購入対象の申請が有効なら成功。対象申請を先に処理していれば拒否。

---

# 5. 状態遷移（5状態）

## 5.1 状態とDB整数値（v2.1で0〜4に整理）

| 状態 | enum名 | DB値 | 予算計上 |
|---|---|---:|---|
| 申請済み | `submitted` | **0** | なし |
| 承認済み | `approved` | **1** | `approved_amount`を確保 |
| 却下 | `rejected` | **2** | なし |
| 購入済み | `purchased` | **3** | `PurchasedEquipment.actual_amount`を支出計上 |
| 購入中止 | `canceled` | **4** | 確保額を解放 |

**改訂方針（確定）：** 開発DBに保持すべきデータがなく、まだ共有・運用していない初期マイグレーションを修正できることを前提に、状態番号を**0、1、2、3、4の連番**へ振り直す。旧値`2=price_reconfirmation_pending`は廃止し、現在の`2`は`rejected`として使用する。`enum`、DBの`CHECK`、テスト、図表をこの対応に統一する。

**注意：** 既存データがあるDBへ単に番号変更を適用すると、旧値`2/3/4`の意味が変わり、データを破壊する。今回の方法は**データのないローカル開発DBをリセットする場合のみ**採用する。本番・共有環境では履歴を編集せずデータ移行用の新規マイグレーションを作成する。

## 5.2 状態遷移図

```mermaid
stateDiagram-v2
    [*] --> submitted
    submitted --> approved: 管理者が初回承認（予算不足なら不可）
    submitted --> rejected: 管理者が却下
    approved --> purchased: 購入確定（超過実績も記録）
    approved --> canceled: 管理者が購入中止
    rejected --> [*]
    purchased --> [*]
    canceled --> [*]
```

- `approved`→`purchased`では**承認額を変更せず**、購入記録を作成する。
- マスタ単価変更では状態遷移を行わない。
- 不正な状態からの再承認・再購入・取消は拒否する。

## 5.3 操作ごとの更新対象

| 操作 | 申請状態 | 主なDB更新 | 確保額／支出額 |
|---|---|---|---|
| 申請作成 | 新規→`submitted` | PR作成 | 変化なし |
| 初回承認 | `submitted`→`approved` | PRの承認情報をセット | 確保額が増える |
| 却下 | `submitted`→`rejected` | PRの状態変更 | 変化なし |
| 購入確定 | `approved`→`purchased` | 購入記録作成＋PR状態変更 | 確保額が減り、実支出が増える |
| 購入中止 | `approved`→`canceled` | PRの状態変更 | 確保額が減る |
| マスタ単価変更 | 変更なし | Equipmentの単価変更のみ | 変化なし |
| 年間予算編集 | 変更なし | Budgetの`amount`変更 | 予算総額が変化 |

---

# 6. データモデル（5モデル）

> 各テーブルは`id: bigint`の主キーと`created_at`・`updated_at`を持つ。MySQLのCHECK制約は対応バージョンで利用する。金額は整数円として保存する。金額と数量の上限（整数乗算のオーバーフローを含む）はアプリ側でも検証する。

## 6.1 User

| カラム | 型 | NULL | 制約・意味 |
|---|---|---|---|
| `name` | string | 不可 | 必須・空白のみ禁止、必要なら長さ上限 |
| `email` | string | 不可 | 必須・メール形式・小文字正規化・一意インデックス |
| `password_digest` | string | 不可 | `has_secure_password`によるハッシュ |
| `admin` | boolean | 不可 | `default: false` |

- `has_many :purchase_requests, dependent: :restrict_with_exception`。
- 管理者がユーザー登録。MVPではユーザーの編集・削除・無効化なし。
- DBの一意インデックスとモデルの`uniqueness`を併用する。MySQLの照合順序による大文字小文字判定も確認する。

## 6.2 Equipment

| カラム | 型 | NULL | 制約・意味 |
|---|---|---|---|
| `name` | string | 不可 | 全備品で一意。名称編集なし |
| `unit_price` | integer | 不可 | 0以上、税込・送料別の**現在参考単価** |
| `active` | boolean | 不可 | `default: true` |

- `has_many :purchase_requests, dependent: :restrict_with_exception`。
- テーブル名は不可算名詞の`equipment`。
- `unit_price`を変更しても関連申請の状態や承認履歴を更新しない。

## 6.3 Budget

| カラム | 型 | NULL | 制約・意味 |
|---|---|---|---|
| `fiscal_year` | integer | 不可 | 4月始まり年度の開始年。ユニーク |
| `amount` | integer | 不可 | 0以上。確保額や支出額より小さくても可 |

- `has_many :purchase_requests, dependent: :restrict_with_exception`。
- DBには`reserved_amount`、`spent_amount`、`remaining_amount`を保存せず、モデルで集計する。
- `Budget#reserved_amount`、`#spent_amount`、`#remaining_amount`、`#overrun_amount`を実装する方針。

## 6.4 PurchaseRequest

| カラム | 型 | NULL | 制約・意味 |
|---|---|---|---|
| `user_id` | bigint | 不可 | `users.id`へのFK |
| `equipment_id` | bigint | 不可 | `equipment.id`へのFK |
| `budget_id` | bigint | **可** | 初回承認まではNULL。承認時に固定 |
| `quantity` | integer | 不可 | 1以上 |
| `status` | integer | 不可 | `default: 0`。**5状態、値は0〜4** |
| `approved_amount` | integer | **可** | 初回承認時に決めた額。0以上。購入後も保持 |
| `unit_price_at_approval` | integer | **可** | **初回承認時のマスタ参考単価**。0以上。購入後も保持 |
| `approved_at` | datetime | **可** | 初回承認日時。購入後も保持 |
| `reason` | text | — | **後続マイグレーションで追加予定**。今回の初期DBには含めない |

`unit_price_at_approval`は旧`last_approved_unit_price`からの**カラム名改訂**。再確定の概念がなくなったため、初回承認時の参考単価であることを名称に表す。`Equipment.unit_price`が後から変わっても、この値は更新しない。

### 状態別の承認情報（DBでも保証）

| 状態 | `budget_id` | `approved_amount` | `unit_price_at_approval` | `approved_at` |
|---|---|---|---|---|
| `submitted=0`、`rejected=2` | NULL | NULL | NULL | NULL |
| `approved=1`、`purchased=3`、`canceled=4` | NOT NULL | NOT NULL | NOT NULL | NOT NULL |

- 4カラムは承認時に**同一の保存操作で**設定する。更新途中だけNULLとなる状態がDBに保存されないようにする。
- **`CHECK`制約**で状態と承認情報のNULL整合性を検証する。`status`の範囲チェックとは別に設ける。
- `belongs_to :user`、`belongs_to :equipment`、`belongs_to :budget, optional: true`、`has_one :purchased_equipment`。
- 初回承認後の`budget_id`、`approved_amount`、`unit_price_at_approval`、`approved_at`を業務ロジックで不変に保つ。DBのNULL検証だけで**値の更新禁止**や正しい**遷移順序**まで保証できるわけではない。
- 提出後は備品・数量を変更しない。

## 6.5 PurchasedEquipment

| カラム | 型 | NULL | 制約・意味 |
|---|---|---|---|
| `purchase_request_id` | bigint | 不可 | PRへのFK、**一意**（1申請1購入記録） |
| `actual_amount` | integer | 不可 | 0以上。承認額を超えてよい |
| `purchased_on` | date | 不可 | 当日以前。過去日の下限なし |

- **`quantity`カラムを持たない（v2.1で重複解消）**。購入数量は常に`purchase_request.quantity`から取得する。
- 申請後の数量変更は禁止、分割購入もないので、数量は申請側に一元化できる。
- `belongs_to :purchase_request`。`equipment_id`も持たず、備品は`purchase_request.equipment`から取得する。
- 1申請で5個購入した場合は、申請の`quantity=5`と紐付く**購入記録1件**を保持する。
- 現在庫を表すテーブルではなく**購入ロットの履歴**である。
- 本書では実テーブル名を`purchased_equipments`として定義する。Railsの自動推論と一致しない場合は`self.table_name = "purchased_equipments"`で明示する。

## 6.6 DB制約一覧

| 制約 | DBで保証 | Model／業務処理で保証 |
|---|---|---|
| `users.email`の一意性 | UNIQUE | 正規化・形式・重複チェック |
| `equipment.name`の一意性 | UNIQUE | 必須・重複チェック |
| `budgets.fiscal_year`の一意性 | UNIQUE | 年度の形式・重複チェック |
| 購入記録の重複 | `purchase_request_id` UNIQUE | 購入確定可能状態の判定 |
| 金額0以上、申請数量1以上 | NOT NULL・CHECK | 数値・範囲の検証 |
| 外部キーの参照整合性 | FOREIGN KEY | Active Recordの関連付け |
| 5状態のみ許可 | `status IN (0,1,2,3,4)`のCHECK | `enum`と状態遷移の検証 |
| 状態別の承認情報NULL整合性 | **追加CHECK**（未承認・却下は全NULL、その他全NOT NULL） | 承認時の一括保存、以後の不変性 |
| `actual_amount <= approved_amount` | **禁止しない** | 承認額超過は警告のみ |
| 予算残額が負でない | **禁止しない** | 初回承認時のみ予算不足を拒否 |
| 購入日が未来でない | DATE・NOT NULL（未来日自体は防げない） | `Date.current`を用いた検証 |
| 購入数量＝申請数量 | **購入テーブルに数量を重複保存しないため不一致が発生しない** | 申請数量を購入履歴で参照 |

**制約の範囲：** MySQLの`CHECK`制約では別テーブルを参照した残額計算、複数行を伴う予算判定、正しい状態遷移の前後関係、購入日の動的な上限（`CURRENT_DATE`）などは保証しない。これらはModelの業務ロジックで扱う。

## 6.7 初期マイグレーションの改訂案（コード例）

> **前提：** 保存すべきデータがないローカル開発DBで、初期マイグレーションをまだ他者・本番環境と共有していないこと。**既存の初期マイグレーションファイルを修正**し、修正後に`bin/rails db:migrate:reset`で初期化する。
> 
> 下記の`ActiveRecord::Migration[8.0]`は例。**実際のプロジェクトで生成されたバージョンに合わせる**こと。MySQLのCHECK制約には対応バージョン（8.0.16以降など）を用いる。

### 6.7.1 `CreateUsers`

```ruby
class CreateUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :users do |t|
      t.string :name, null: false
      t.string :email, null: false
      t.string :password_digest, null: false
      t.boolean :admin, null: false, default: false
      t.timestamps
    end
    add_index :users, :email, unique: true
  end
end
```

### 6.7.2 `CreateEquipment`

```ruby
class CreateEquipment < ActiveRecord::Migration[8.0]
  def change
    create_table :equipment do |t|
      t.string :name, null: false
      t.integer :unit_price, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :equipment, :name, unique: true
    add_check_constraint :equipment, "unit_price >= 0", name: "equipment_unit_price_nonnegative"
  end
end
```

### 6.7.3 `CreateBudgets`

```ruby
class CreateBudgets < ActiveRecord::Migration[8.0]
  def change
    create_table :budgets do |t|
      t.integer :fiscal_year, null: false
      t.integer :amount, null: false
      t.timestamps
    end
    add_index :budgets, :fiscal_year, unique: true
    add_check_constraint :budgets, "amount >= 0", name: "budgets_amount_nonnegative"
  end
end
```

### 6.7.4 `CreatePurchaseRequests`

```ruby
class CreatePurchaseRequests < ActiveRecord::Migration[8.0]
  def change
    create_table :purchase_requests do |t|
      t.references :user, null: false, foreign_key: true
      t.references :equipment, null: false, foreign_key: { to_table: :equipment }
      t.references :budget, null: true, foreign_key: true
      t.integer :quantity, null: false
      t.integer :status, null: false, default: 0
      t.integer :approved_amount
      t.integer :unit_price_at_approval
      t.datetime :approved_at
      t.timestamps
    end

    add_check_constraint :purchase_requests,
                         "quantity >= 1",
                         name: "purchase_requests_quantity_positive"
    add_check_constraint :purchase_requests,
                         "approved_amount >= 0",
                         name: "purchase_requests_approved_amount_nonnegative"
    add_check_constraint :purchase_requests,
                         "unit_price_at_approval >= 0",
                         name: "purchase_requests_unit_price_nonnegative"
    add_check_constraint :purchase_requests,
                         "status IN (0, 1, 2, 3, 4)",
                         name: "purchase_requests_status_valid"

    add_check_constraint :purchase_requests, <<~SQL.squish,
      (
        status IN (0, 2)
        AND budget_id IS NULL
        AND approved_amount IS NULL
        AND unit_price_at_approval IS NULL
        AND approved_at IS NULL
      )
      OR
      (
        status IN (1, 3, 4)
        AND budget_id IS NOT NULL
        AND approved_amount IS NOT NULL
        AND unit_price_at_approval IS NOT NULL
        AND approved_at IS NOT NULL
      )
    SQL
    name: "purchase_requests_approval_fields_valid"
  end
end
```

**意図：** `submitted/rejected`は承認情報が一切なく、`approved/purchased/canceled`では承認情報がすべて埋まっている状態だけをDBに許可する。NULLの個別許容は変更せず、状態に応じた複合`CHECK`制約を追加する。

### 6.7.5 `CreatePurchasedEquipments`

```ruby
class CreatePurchasedEquipments < ActiveRecord::Migration[8.0]
  def change
    create_table :purchased_equipments do |t|
      t.references :purchase_request,
                   null: false,
                   foreign_key: true,
                   index: { unique: true }
      t.integer :actual_amount, null: false
      t.date :purchased_on, null: false
      t.timestamps
    end

    add_check_constraint :purchased_equipments,
                         "actual_amount >= 0",
                         name: "purchased_equipments_actual_amount_nonnegative"
  end
end
```

### 6.7.6 開発DBの再作成・確認

```bash
# まず接続先DBを確認（本番や共有DBでは実行しない）
bin/rails db:migrate:status

# ローカル開発DBの全データを削除して、修正したマイグレーションを先頭から再実行
bin/rails db:migrate:reset

# 反映を確認
bin/rails db:migrate:status

# テストDBも新スキーマへ準備
RAILS_ENV=test bin/rails db:prepare
# 旧構造が残っていないか、必要に応じてテストDBのスキーマも確認
```

- **`db:migrate:reset`はDBを削除して作り直す破壊的操作**。必要なデータがないこと、接続先が開発DBであることを確認してから実行する。
- `db:reset`は保存済みのスキーマファイルを元に復元するため、今回の目的である「修正した全マイグレーションの再実行」には`db:migrate:reset`を使う。
- `db/schema.rb`（または`db/structure.sql`）のテーブル・カラム・インデックス・CHECKを確認する。
- **まだリセットやModel実装が完了したわけではない**。上記は実行手順である。

---

# 7. ER図・クラス設計

## 7.1 ER図

```mermaid
erDiagram
    USER ||--o{ PURCHASE_REQUEST : submits
    EQUIPMENT ||--o{ PURCHASE_REQUEST : requested_for
    BUDGET |o--o{ PURCHASE_REQUEST : allocated_to
    PURCHASE_REQUEST ||--o| PURCHASED_EQUIPMENT : results_in

    USER {
        bigint id PK
        string name
        string email UK
        string password_digest
        boolean admin
        datetime created_at
        datetime updated_at
    }
    EQUIPMENT {
        bigint id PK
        string name UK
        integer unit_price
        boolean active
        datetime created_at
        datetime updated_at
    }
    BUDGET {
        bigint id PK
        integer fiscal_year UK
        integer amount
        datetime created_at
        datetime updated_at
    }
    PURCHASE_REQUEST {
        bigint id PK
        bigint user_id FK
        bigint equipment_id FK
        bigint budget_id FK "nullable until approval"
        integer quantity
        integer status "0 1 2 3 4"
        integer approved_amount "nullable"
        integer unit_price_at_approval "nullable"
        datetime approved_at "nullable"
        datetime created_at
        datetime updated_at
    }
    PURCHASED_EQUIPMENT {
        bigint id PK
        bigint purchase_request_id FK,UK
        integer actual_amount
        date purchased_on
        datetime created_at
        datetime updated_at
    }
```

> `reason`は追加予定のため現行ER図に入れない。PK=主キー、FK=外部キー、UK=ユニークキー。

## 7.2 UMLクラス図（主な業務メソッド）

```mermaid
classDiagram
    direction TB
    class User {
        +name
        +email
        +password_digest
        +admin
        +authenticate(password)
    }
    class Equipment {
        +name
        +unit_price
        +active
    }
    class Budget {
        +fiscal_year
        +amount
        +reserved_amount()
        +spent_amount()
        +remaining_amount()
        +overrun_amount()
    }
    class PurchaseRequest {
        +user_id
        +equipment_id
        +budget_id
        +quantity
        +status
        +approved_amount
        +unit_price_at_approval
        +approved_at
        +approve!(amount:)
        +reject!()
        +confirm_purchase!(actual_amount:, purchased_on:)
        +cancel!()
    }
    class PurchasedEquipment {
        +purchase_request_id
        +actual_amount
        +purchased_on
    }
    User "1" --> "0..*" PurchaseRequest
    Equipment "1" --> "0..*" PurchaseRequest
    Budget "0..1" --> "0..*" PurchaseRequest
    PurchaseRequest "1" --> "0..1" PurchasedEquipment
```

## 7.3 Active Recordの関連付け（コード方針）

```ruby
class User < ApplicationRecord
  has_secure_password
  has_many :purchase_requests, dependent: :restrict_with_exception
end

class Equipment < ApplicationRecord
  has_many :purchase_requests, dependent: :restrict_with_exception
end

class Budget < ApplicationRecord
  has_many :purchase_requests, dependent: :restrict_with_exception
end

class PurchaseRequest < ApplicationRecord
  belongs_to :user
  belongs_to :equipment
  belongs_to :budget, optional: true
  has_one :purchased_equipment, dependent: :restrict_with_exception

  enum :status, {
    submitted: 0,
    approved: 1,
    rejected: 2,
    purchased: 3,
    canceled: 4
  }
end

class PurchasedEquipment < ApplicationRecord
  self.table_name = "purchased_equipments" # 実際のテーブル名に合わせる
  belongs_to :purchase_request
  has_one :equipment, through: :purchase_request
end
```

- `dependent: :restrict_with_exception`はRailsの`destroy`時に関連履歴の破壊を防ぐ。
- FK制約も使って、Railsを介さない削除から参照整合性を守る。
- 申請自体に購入記録がない場合、関連制約だけでは申請削除を一律に防げない。MVPでは削除アクションを定義しない。
- `has_secure_password`、メール正規化・形式、空文字禁止、パスワード長などのバリデーションはモデル実装で追加。

---

# 8. 画面設計（15画面）

## 8.1 画面一覧

| ID | 画面 | 利用者 | 用途 |
|---|---|---|---|
| S01 | ログイン | 全員 | メール・パスワードで認証 |
| S02 | 備品一覧 | 全員 | 有効な備品を一覧表示し申請画面へ |
| S03 | 購入申請 | 全員 | 数量を入力し申請を作成 |
| S04 | 購入申請一覧 | 全員 | 自分の申請／管理者は全申請を絞り込み |
| S05 | 購入申請詳細 | 全員 | 申請情報と管理者の状態別操作 |
| S06 | 購入済み備品一覧 | 全員 | 購入ロット・購入日・実購入額を閲覧 |
| S07 | ユーザー登録 | 管理者 | 氏名・メール・権限を入力 |
| S08 | 備品マスタ一覧 | 管理者 | 全備品・有効状態を閲覧し編集へ |
| S09 | 備品マスタ登録 | 管理者 | 新規備品名・単価登録 |
| S10 | 備品マスタ編集 | 管理者 | 単価・有効状態変更 |
| S11 | 年間予算一覧 | 管理者 | 年度別の総額・確保額・実支出・残額 |
| S12 | 年間予算登録 | 管理者 | 年度・予算額登録 |
| S13 | 年間予算編集 | 管理者 | 予算額変更・超過警告 |
| S14 | ユーザー登録完了 | 管理者 | 自動生成の初期パスワードを一時表示 |
| S15 | ユーザー一覧 | 管理者 | 登録済み氏名・メール・権限を表示し登録へ |

ログアウト（UC02）は共通ナビから実行し、専用ページは設けない。

## 8.2 共通ナビと認可

- メンバー向け共通ナビ：**備品一覧／購入申請一覧／購入済み備品一覧／ログアウト**。
- 管理者向け追加メニュー：**ユーザー一覧／ユーザー登録／備品マスタ／年度予算**。
- 管理者でも一般向けの備品一覧は閲覧でき、申請できる。
- 共通画面と管理者画面を別のControllerに分ける。管理者専用ページは`/admin`配下。
- 表示条件だけでなく、Controllerの認証・認可で機能とデータを保護する。

## 8.3 S01 ログイン

- 入力：メールアドレス、パスワード。
- 成功→S02、失敗→エラー表示して同じ画面。
- 未ログインユーザーが保護対象を開いたときはログイン画面へ。

## 8.4 S02 備品一覧

- 有効な備品の名称、税込・送料別の現在単価を表示。
- 各備品の「申請する」→`/purchase_requests/new?equipment_id=N`。
- 保存時点で無効な備品なら新規申請を拒否する。古い画面からの操作に注意。

## 8.5 S03 購入申請

- 選択備品名、現在単価、単価×数量の参考金額、数量入力欄（1以上）。
- 成功→S04。失敗→入力を保持してエラー表示。
- 申請理由は追加予定。実装した時点で入力欄・DB・テストを追加する。
- 申請前に承認額や年度予算の入力は求めない。

## 8.6 S04 申請一覧

### メンバー

- 自分の申請を全状態で一覧表示（初期表示は全件）。
- 申請日、備品、数量、状態、承認額（未承認は「—」）、詳細リンクを表示。
- 他人の申請は表示せず、IDの直接指定による閲覧も禁止する。

### 管理者

- 初期表示：**要対応＝`submitted`**。旧「再確定待ち」を含めない。
- フィルタ：要対応、すべて、申請済み、承認済み、却下、購入済み、購入中止。
- 表示範囲：「全申請」／「自分の申請」。
- 並び替え：申請日が古い順・新しい順、参考金額が高い順。
- 表示列：申請者、申請日、備品、数量、**現在マスタ単価×数量の参考金額**、状態、詳細。
- 上部に現在年度の予算状況を**参考情報**として表示。残額が負なら超過額も表示する。
- 承認済みは購入待ちの状態フィルタで確認できる。要対応に自動的には含めない。
- 詳細から戻るときは元の`status`・`sort`・`scope`等の条件を維持する。
- 個別申請にひも付く年度と現在年度が異なる可能性がある。承認・購入判断は**S05の対象年度の情報**を使用する。

## 8.7 S05 申請詳細

### 共通の申請情報

- 申請ID、申請者、申請日時、備品名、数量、状態。
- **現在マスタ参考単価／参考金額**と**承認時参考単価／承認額**を区別して表示する。
- 初回承認後は承認日時とひも付く年度を表示する。
- 購入済みでは購入日、実購入額、当初承認額との差額を表示する。
- メンバーは自分の申請の情報だけ閲覧でき、管理者操作・予算詳細は表示しない。

### 管理者用の予算情報（表示順確定）

1. **予算残額**（負なら赤系警告と超過額）
2. 年間予算額
3. **予算確保額（未購入分）**
4. **購入済み金額**

- `submitted`：初回承認を行う予定の**現在年度**。未登録なら「予算未登録」と表示して承認を無効化。
- `approved`、`purchased`、`canceled`：**初回承認年度**の予算状況。
- `rejected`：ひも付く予算がないため予算欄は省略。
- 申請画面上の集計値は参考。操作の最終処理時にサーバー側で最新情報を再計算する。

### 状態ごとの管理者フォーム

| 状態 | 表示する入力・情報 | 操作 |
|---|---|---|
| `submitted` | 参考金額、承認額（初期値は参考金額）、承認後の予想残額 | **承認／却下** |
| `approved` | 承認時参考単価、承認額、購入日、実購入額（初期値＝承認額）、確認チェック、承認額との差、購入後の予想残額・超過額 | **購入確定／購入中止** |
| `rejected` | 申請情報 | 操作なし |
| `purchased` | 実購入額、購入日、承認額との差額 | 操作なし |
| `canceled` | 承認情報、購入中止済み | 操作なし |

- 状態別フォームは画面に**常時表示**し、展開ボタンを用意しない。
- **「再確定待ちに変更」「再確定」ボタン・フォームは削除する。**
- 購入確定時、承認額との差が正なら「承認額を超過しています」と金額を表示する。
- 操作時の予想予算残額が負なら「年度予算を超過する見込み」と警告するが、**購入確定ボタンは無効化しない**。
- 確認チェックは購入内容・購入事実に対するもので、年度予算の再確認を強制する条件ではない。
- 操作成功→S04に戻る。失敗→S05で入力とエラーを保持する。

## 8.8 S06 購入済み備品一覧

- 全員が閲覧可能。備品名、購入数量（**`purchased_equipment.purchase_request.quantity`を参照**）、購入日、実購入額（税込・送料込み）、必要なら申請番号を表示。
- 同じ備品の別購入申請は別行。購入ロット履歴であり、現在庫一覧ではない。

## 8.9 S07 ユーザー登録

- 入力：名前、メール、権限（メンバー／管理者）。パスワードは入力させずランダム生成。
- 成功→S14。失敗→S07にエラー表示。

## 8.10 S08 備品マスタ一覧

- 全備品の名称、単価、有効／無効、編集リンク。
- 新規登録→S09、編集→S10。**一覧画面では有効状態を変更しない。**

## 8.11 S09 備品マスタ登録

- 名前・現在参考単価を登録。重複名は禁止。
- 成功→S08、失敗→フォーム。

## 8.12 S10 備品マスタ編集

- 名称は表示のみ。単価（0以上）と有効／無効を変更。
- **単価更新に伴う申請の状態変更や一括更新は行わない。**
- 成功→S08、失敗→フォーム。

## 8.13 S11 年間予算一覧

- 年度、予算総額、**予算確保額（未購入分）**、**購入済み金額**、**予算残額**、編集リンク。
- 残額が負の年度は**超過額**を明示する。
- 過去・現在・未来の年度を表示する。

## 8.14 S12 年間予算登録

- 年度と予算額（0以上）を登録。年度重複は不可。
- 成功→S11、失敗→フォーム。

## 8.15 S13 年間予算編集

- 年度、現在の予算総額・確保額・支出額・残額を表示。
- 新しい予算額（0以上）を入力。**予算超過が生じても変更できる。**
- 超過となる場合、更新前に警告と変更後の予想超過額を表示する。
- 保存時は他の管理者の処理を反映した最新値で集計し、成功後の予算状況を表示する。予算額が負なら入力エラー。
- 成功→S11、失敗→フォーム。

## 8.16 S14 ユーザー登録完了

- 登録成功、氏名・メール・権限、生成された初期パスワードを一時表示。
- コピー用表示と「画面を離れると原則再表示できない」注意書き。
- POST成功時の`create`レスポンスで描画。別のGETルートは作らない。
- 平文パスワードを`flash`やセッションに入れない。キャッシュ抑止を行う。

## 8.17 S15 ユーザー一覧（新規追加）

- 管理者のみ。氏名、メールアドレス、権限を一覧表示。
- 「新規ユーザー登録」リンク→S07。
- ユーザーの詳細・編集・削除操作はMVPでは表示しない。

---

# 9. 主要な画面ワイヤーフレーム（テキスト清書）

## 9.1 S04 管理者：申請一覧

```text
┌───────────────────────────────────────────────────────────────┐
│ 備品一覧 | 申請一覧 | 購入履歴 | 管理メニュー                   │
├───────────────────────────────────────────────────────────────┤
│ 購入申請一覧（管理者）                                        │
│                                                               │
│ 2026年度の予算状況【参考】                                    │
│ 残額 -5,000円【予算超過 5,000円】 予算総額 100,000円          │
│ 確保額 20,000円  購入済み金額 85,000円                        │
│ ※個別申請の予算判断は詳細画面で実施                          │
│                                                               │
│ 表示範囲 [全申請▼] 状態 [要対応▼] 並び順 [古い順▼]           │
│                                                               │
│ 申請者  申請日   備品名      数量  現在参考金額 状態    詳細    │
│ 山田    11/18    モニター     1     25,000円   申請済  詳細 > │
│ 佐藤    11/19    キーボード   2     12,000円   申請済  詳細 > │
└───────────────────────────────────────────────────────────────┘
```

## 9.2 S05 管理者：申請済み

```text
┌──────────────────────────────────────────────────┐
│ 購入申請詳細             [申請済み]              │
│ ■ 申請情報                                       │
│ 申請者 / 申請日 / 備品 / 数量                     │
│ 現在の参考単価 4,000円 / 参考合計 12,000円       │
│                                                  │
│ ■ 2026年度の予算状況                            │
│ 残額 37,000円                                    │
│ 年間予算100,000円  確保額35,000円  購入額28,000円  │
│                                                  │
│ ■ 管理者操作                                     │
│ 承認額（税込・送料込）[12,000]                   │
│ 承認後の予想残額 25,000円                        │
│ [却下]                              [承認]       │
└──────────────────────────────────────────────────┘
```

## 9.3 S05 管理者：承認済み／購入確定

```text
┌──────────────────────────────────────────────────┐
│ 購入申請詳細             [承認済み]              │
│ ■ 申請情報                                       │
│ 承認時参考単価 10,000円 / 当初承認額 10,000円    │
│ ■ 承認年度の予算状況                            │
│ 残額 3,000円  年間予算... 確保額... 購入額...     │
│ ■ 管理者操作                                     │
│ 購入日         [2026-11-22]                       │
│ 実購入額（税込・送料込） [12,000]                │
│ ⚠ 承認額を2,000円超過しています                │
│ 購入確定後の予想残額 1,000円                    │
│ □ 購入事実・備品・数量・金額・日付を確認した     │
│ [購入中止]                         [購入確定]   │
│ ※超過しても購入記録は登録する                    │
└──────────────────────────────────────────────────┘
```

## 9.4 S05／S04：購入確定後に年度予算がマイナスの場合

```text
┌────────────────────────────────────────────────────────┐
│ ✓ 購入を確定しました                                │
│   実購入額 12,000円 / 購入日 2026-11-22            │
│ ⚠ 2026年度の予算を4,000円超過しています            │
│   ※確定時点の最新予算状況を反映                    │
└────────────────────────────────────────────────────────┘
```

- 購入確定フォームを開いていた間に他の管理者が予算額を変更・購入確定しても、対象申請が承認済みなら再確認を強制しない。
- 表示値は確定時点または新しく描画した時点のスナップショットであり、他者操作で後から変わり得る。

## 9.5 S13 年間予算編集（超過警告）

```text
┌───────────────────────────────────────────────┐
│ 2026年度の予算編集                           │
│ 現在予算額         100,000円                 │
│ 確保額              20,000円                 │
│ 購入済み金額        85,000円                 │
│ 変更後予算額       [90,000]                  │
│ ⚠ 変更後の予算残額は -15,000円（超過）       │
│ [戻る]                          [更新]        │
└───────────────────────────────────────────────┘
```

## 9.6 S15 ユーザー一覧

```text
┌───────────────────────────────────────────────┐
│ ユーザー一覧               [新規ユーザー登録]│
│ 氏名        メールアドレス           権限     │
│ 山田太郎    yamada@example.com       管理者   │
│ 佐藤花子    sato@example.com        メンバー │
│ ※編集・削除はMVP対象外                       │
└───────────────────────────────────────────────┘
```

---

# 10. 画面遷移

```mermaid
flowchart TB
    LOGIN["S01 ログイン"]
    EQUIPMENT["S02 備品一覧"]
    APPLY["S03 購入申請"]
    REQUESTS["S04 申請一覧"]
    DETAIL["S05 申請詳細"]
    PURCHASED["S06 購入済み備品一覧"]
    USERLIST["S15 ユーザー一覧"]
    USERNEW["S07 ユーザー登録"]
    USERDONE["S14 ユーザー登録完了"]
    MASTER["S08 備品マスタ一覧"]
    MASTERNEW["S09 備品マスタ登録"]
    MASTEREDIT["S10 備品マスタ編集"]
    BUDGETS["S11 年間予算一覧"]
    BUDGETNEW["S12 年間予算登録"]
    BUDGETEDIT["S13 年間予算編集"]

    LOGIN -->|成功| EQUIPMENT
    EQUIPMENT -->|申請する| APPLY
    APPLY -->|作成成功| REQUESTS
    REQUESTS -->|詳細| DETAIL
    DETAIL -->|管理操作成功・戻る| REQUESTS
    DETAIL -->|入力エラー| DETAIL
    EQUIPMENT -. 共通ナビ .-> PURCHASED
    EQUIPMENT -. 共通ナビ .-> REQUESTS
    EQUIPMENT -. 管理者ナビ .-> USERLIST
    USERLIST -->|登録| USERNEW
    USERNEW -->|成功| USERDONE
    USERDONE -->|続けて登録| USERNEW
    EQUIPMENT -. 管理者ナビ .-> MASTER
    MASTER -->|新規| MASTERNEW
    MASTER -->|編集| MASTEREDIT
    MASTERNEW -->|成功| MASTER
    MASTEREDIT -->|成功| MASTER
    EQUIPMENT -. 管理者ナビ .-> BUDGETS
    BUDGETS -->|新規| BUDGETNEW
    BUDGETS -->|編集| BUDGETEDIT
    BUDGETNEW -->|成功| BUDGETS
    BUDGETEDIT -->|成功| BUDGETS
```

- 実線は代表的な業務遷移。破線はナビゲーション。
- S05の管理者操作が成功したらS04に戻り、元の一覧条件を可能な限り維持する。
- S14は独立したGETページではなく、S07の成功POST応答である。

---

# 11. ルーティング・Controller・View構成

## 11.1 ルーティング（確定方針）

```ruby
# config/routes.rb
Rails.application.routes.draw do
  root "equipment#index"

  # 認証（ログインセッションは現在ユーザーにつき1つ）
  resource :session, only: [:new, :create, :destroy]

  # 一般メンバー・管理者共通
  resources :equipment, only: [:index]
  resources :purchase_requests, only: [:index, :show, :new, :create]
  resources :purchased_equipments, only: [:index]

  # 管理者専用
  namespace :admin do
    resources :users, only: [:index, :new, :create]
    resources :equipment, only: [:index, :new, :create, :edit, :update]
    resources :budgets, only: [:index, :new, :create, :edit, :update]

    resources :purchase_requests, only: [] do
      member do
        patch :approve
        patch :reject
        patch :confirm_purchase
        patch :cancel
      end
    end
  end
end
```

**削除したルート**：`patch :reconfirm`、`patch :request_reconfirmation`。

### 共通`equipment#index`と管理者`admin/equipment#index`について

| URL | Controller | 役割 |
|---|---|---|
| `/equipment` | `EquipmentController#index` | 有効備品のみ・申請画面へ |
| `/admin/equipment` | `Admin::EquipmentController#index` | 全備品・マスタ登録・編集へ |

両者は同じ`Equipment`モデルを使うが、画面の目的・表示対象・権限が異なるため、冗長な重複ではない。

### 主なGETルートと画面

| ID | パス | アクション |
|---|---|---|
| S01 | `/session/new` | `SessionsController#new` |
| S02 | `/equipment` | `EquipmentController#index` |
| S03 | `/purchase_requests/new?equipment_id=N` | `PurchaseRequestsController#new` |
| S04 | `/purchase_requests` | `PurchaseRequestsController#index` |
| S05 | `/purchase_requests/:id` | `PurchaseRequestsController#show` |
| S06 | `/purchased_equipments` | `PurchasedEquipmentsController#index` |
| S07 | `/admin/users/new` | `Admin::UsersController#new` |
| S08 | `/admin/equipment` | `Admin::EquipmentController#index` |
| S09 | `/admin/equipment/new` | `Admin::EquipmentController#new` |
| S10 | `/admin/equipment/:id/edit` | `Admin::EquipmentController#edit` |
| S11 | `/admin/budgets` | `Admin::BudgetsController#index` |
| S12 | `/admin/budgets/new` | `Admin::BudgetsController#new` |
| S13 | `/admin/budgets/:id/edit` | `Admin::BudgetsController#edit` |
| S14 | 独立GETなし | `Admin::UsersController#create`成功応答 |
| S15 | `/admin/users` | `Admin::UsersController#index` |

### 状態変更ルート

| HTTP | URL | アクション | Modelメソッド |
|---|---|---|---|
| PATCH | `/admin/purchase_requests/:id/approve` | `Admin::PurchaseRequestsController#approve` | `PurchaseRequest#approve!(amount:)` |
| PATCH | `/admin/purchase_requests/:id/reject` | `#reject` | `#reject!` |
| PATCH | `/admin/purchase_requests/:id/confirm_purchase` | `#confirm_purchase` | `#confirm_purchase!(actual_amount:, purchased_on:)` |
| PATCH | `/admin/purchase_requests/:id/cancel` | `#cancel` | `#cancel!` |

- 特定申請への操作なので`resources ... do member ... end`を使う。
- `namespace :admin`はパスとControllerを分離するだけで、自動的に認可するわけではない。

## 11.2 Controllerの役割

| Controller | 主な責務 |
|---|---|
| `SessionsController` | ログイン・ログアウト |
| `EquipmentController` | 申請可能な備品一覧 |
| `PurchaseRequestsController` | 申請一覧・詳細・新規作成、本人／管理者による閲覧範囲制限 |
| `PurchasedEquipmentsController` | 全員向け購入履歴一覧 |
| `Admin::BaseController` | 管理者認可の共通処理 |
| `Admin::UsersController` | ユーザー一覧・登録・初期パスワードの成功表示 |
| `Admin::EquipmentController` | 備品マスタの一覧・登録・単価／有効状態更新 |
| `Admin::BudgetsController` | 予算の一覧・登録・編集、超過警告 |
| `Admin::PurchaseRequestsController` | 4つの状態変更アクション。入力受付、Model呼出し、結果に応じた画面遷移 |

## 11.3 Modelの役割

| Model | 主な責務 |
|---|---|
| `User` | 認証、アカウント属性・バリデーション |
| `Equipment` | 備品・単価・有効状態のバリデーション。単価変更でPR状態を変更しない |
| `Budget` | 予算総額、確保額・購入済み額・残額・超過額の計算 |
| `PurchaseRequest` | 状態の妥当性、初回承認、却下、購入確定、購入中止、トランザクション管理 |
| `PurchasedEquipment` | 購入日・実購入額のバリデーション、購入事実の記録。数量は申請側から参照 |

- サービスクラスを作成せず、業務処理は`PurchaseRequest`モデルを中心に実装する。
- Controllerで予算集計・多テーブル更新ロジックを重複実装しない。
- `Equipment`や`Budget`の単独更新は各Modelに閉じた通常の更新処理を使う。ただし変更時の予算警告計算などはモデルのメソッドを呼ぶ。

## 11.4 `PurchaseRequest`モデルのメソッド案

```ruby
# 実装するメソッドのシグネチャ例。内部処理は省略。
class PurchaseRequest < ApplicationRecord
  class InvalidTransitionError < StandardError; end
  class BudgetUnavailableError < StandardError; end
  class InsufficientBudgetError < StandardError; end

  def approve!(amount:)
    # 初回承認年度・予算・状態・入力を検証して更新
  end

  def reject!
    # submittedのみをrejectedに変更
  end

  def confirm_purchase!(actual_amount:, purchased_on:)
    # approvedのみ。実購入額の超過は許容。
    # 購入記録作成と状態変更を一体で処理
  end

  def cancel!
    # approvedのみをcanceledに変更
  end
end
```

- 上記は**実装方針の概略**。すぐ実行できる完成コードではない。
- Modelの`!`メソッドで業務上の失敗を例外等で表し、Controllerが適切に扱う。
- 予期しないDB障害まで一律に捕捉しない。

## 11.5 Viewとパーシャル

```text
app/views/
├── sessions/
│   └── new.html.erb
├── equipment/
│   └── index.html.erb
├── purchase_requests/
│   ├── index.html.erb
│   ├── new.html.erb
│   ├── show.html.erb
│   ├── _request_information.html.erb
│   ├── _budget_information.html.erb
│   ├── _admin_actions.html.erb
│   ├── _approval_form.html.erb
│   └── _purchase_form.html.erb
├── purchased_equipments/
│   └── index.html.erb
└── admin/
    ├── users/
    │   ├── index.html.erb
    │   ├── new.html.erb
    │   └── created.html.erb
    ├── equipment/
    │   ├── index.html.erb
    │   ├── new.html.erb
    │   ├── edit.html.erb
    │   └── _form.html.erb
    └── budgets/
        ├── index.html.erb
        ├── new.html.erb
        ├── edit.html.erb
        └── _form.html.erb
```

- `show.html.erb`を共通画面とし、申請情報・管理者予算情報・状態別管理者操作に分ける。
- `_admin_actions.html.erb`で`submitted`→`_approval_form`、`approved`→`_purchase_form`を描画。終端状態にはフォームを描画しない。
- **旧`_reconfirmation_form.html.erb`は不要**。
- `Admin::PurchaseRequestsController`で業務エラーが発生した場合、共通の`purchase_requests/show`テンプレートを描画する等して入力・エラーを保持する。
- 管理者の承認・購入確定などはそれぞれ独立フォームにし、`form_with`・`button_to`を使い分ける。

## 11.6 操作成功・失敗時の画面遷移

| 操作 | 成功 | 業務エラー時 |
|---|---|---|
| ログイン | S02 | S01でエラー |
| 購入申請 | S04 | S03で入力保持・エラー |
| 承認・却下 | S04（条件を保持） | S05で入力保持・エラー |
| 購入確定 | **S04**。成功メッセージと、必要なら対象年度の超過警告 | S05で入力保持・エラー |
| 購入中止 | S04（条件を保持） | S05でエラー |
| ユーザー登録 | S14を`create`応答で描画 | S07でエラー |
| 備品登録／編集 | S08 | それぞれのフォーム |
| 年度予算登録／編集 | S11。必要なら超過警告 | それぞれのフォーム |

- S04→S05の絞り込み・並び替え・表示範囲をクエリパラメータ等で引き継ぐ。
- 購入確定後の超過通知では**対象申請の計上年度**を使う。現在年度と異なる場合があるため、「何年度の超過か」を必ず明示する。

---

# 12. トランザクション・排他制御・失敗時の扱い

## 12.1 保証するべき不変条件

1. **初回承認により新たに年度予算残額がマイナスにならない**（既に負の場合も承認を拒否）。
2. **購入確定では、予算超過していても事実を記録する**。年度予算残額が非負であることは全操作共通の不変条件ではない。
3. 1申請につき購入記録は最大1件。
4. `PurchaseRequest.status=purchased`と購入記録作成は同じトランザクションで成功・失敗する。
5. 同じ申請に対する状態変更は重複適用しない。
6. 初回承認後の`budget_id`・`approved_amount`・`approved_at`・`unit_price_at_approval`は保持する。
7. マスタ単価・有効状態の変更は既存承認の状態を変更しない。

## 12.2 同時承認

**危険な例：** 予算残額10,000円のとき管理者AとBがそれぞれ8,000円の別申請を同時承認すると、古い残額を両方が使うと16,000円の承認が通ってしまう。

**対策：** 同じ年度の`Budget`行をロックしてから整合した最新の予算集計を行い、承認の判定と申請状態の更新を同一トランザクションで行う。2件目は1件目の更新後残額を参照し、足りなければ拒否する。

## 12.3 購入確定の同時実行

- 購入確定と購入中止、購入確定と再度の購入確定は同じPRへの競合として扱う。
- 必要な行をロックし、`approved`であることを**ロック取得後に**再確認する。
- 購入記録の`purchase_request_id`にDBのUNIQUEを設け、アプリの状態チェックをすり抜けた場合も二重記録を防ぐ。
- `PurchasedEquipment`作成とPRの`purchased`への更新は**一つのトランザクション**。

## 12.4 予算変更・別の購入確定との競合

- 予算変更・初回承認・購入確定・購入中止が**同じ年度の予算行**をロックする方針で処理を直列化する。
- `Budget.amount`と確保額・購入済み額の集計は最新の整合した状態から行う。
- MySQLの`REPEATABLE READ`のスナップショット読み取りに注意し、**ロック取得後の読み取りが古いスナップショットを返さない**よう実装・テストで検証する。必要に応じて分離レベル・ロッキングリード・クエリ設計を調整する。
- 複数モデルにロックが必要なら、業務アクション間で**統一したロック取得順序**を採用し、デッドロックやロック待ちを考慮する。
- 予算残額が負であっても購入確定・予算編集は成功させる。**残額が変わっただけで購入フォームの再提出は要求しない。**
- ただし、処理対象のPRが承認済み以外になった場合は拒否する。

### 例：古い購入確定画面から送信された場合

1. 管理者AがS05を表示。予算残額5,000円、対象PRの承認額10,000円。
2. 管理者Bの操作で予算残額が−2,000円になる。
3. 管理者Aが対象PRの購入日と実購入額12,000円を入力し確定する。
4. サーバーが最新状態と残額を確認。PRが`approved`で入力が妥当なので購入記録を作成する。
5. 更新後残額は`−2,000 + 10,000 − 12,000 = −4,000円`。成功通知に**「計上年度の予算を4,000円超過」**と表示する。
6. 他の管理者が対象PR自体を先に購入確定していた場合は、その操作を重複適用せずエラーにする。

## 12.5 単価変更・無効化との競合

- マスタ単価変更では承認済みの状態を変更しないため、**購入確定との間に価格再確定待ちの競合は生じない**。
- 初回承認時には最新のマスタ単価を参考価格として記録する。表示から承認までに変更されていたら、サーバーで使用した参考単価が確定値となる。
- 参考単価の厳密な同時更新整合性が必要なら`Equipment`行のロックを使用する。複数レコードのロック順序を統一する。
- 新規申請時に備品が無効化されていた場合は拒否する。既存申請の処理には影響しない。

## 12.6 エラーとユーザーへの通知

| 事象 | 処理 | 通知 |
|---|---|---|
| 承認予定年度の予算なし | 承認拒否 | 「対象年度の予算が未登録です」 |
| 承認額が残額を超過 | 承認拒否 | 必要額・不足額を表示 |
| 申請が既に処理されている | 更新拒否 | 「最新の状態を確認してください」 |
| 実購入額が承認額超過 | **購入確定成功** | 差額を明示して警告 |
| 購入確定後に年度予算超過 | **購入確定成功** | 計上年度と超過額を表示 |
| フォーム表示中に他者が予算を変更 | **購入確定可能** | 確定後の最新状況を表示。再確認不要 |
| 購入日が未来 | 更新拒否 | 日付の入力エラー |
| 金額が負、数量が不正 | 更新拒否 | 入力のエラー |
| 購入内容の確認チェックなし | 更新拒否 | 確認を促す |
| 重複購入確定 | 更新拒否 | 購入済みを通知 |
| 未ログイン／一般メンバーの管理操作 | アクセス拒否／ログイン誘導 | 適切な認証・認可メッセージ |

---

# 13. テスト設計・受け入れ基準

## 13.1 Modelテスト

- User：名前・メール必須、正規化、一意性、`has_secure_password`、正・誤パスワード、`admin=false`の既定値。
- Equipment：名前一意、単価0以上、有効・無効。**単価変更で関連する承認済みPRの状態が変わらない**。
- Budget：年度一意、予算額0以上、確保額・支出額・残額・超過額の計算。**残額負を正常値として扱う**。
- PurchaseRequest：数量、5状態の明示enum、状態別承認情報、未登録年度で承認不可、予算不足で承認不可。
- PurchasedEquipment：実購入額0以上（**承認額超過は許可**）、日付が未来不可、1申請1記録。**数量カラムを持たず、購入数量は申請数量から取得**。
- マイグレーション：5状態を**0〜4**に再割当てし、DBのCHECKで範囲と状態別NULL整合性を保証。`unit_price_at_approval`への改名と購入数量の一元化を検証。

## 13.2 予算・状態遷移のテスト例

| テスト | 期待結果 |
|---|---|
| 予算未登録で申請を作成 | 成功 |
| 予算未登録で承認 | 拒否 |
| 残額10,000円に8,000円承認 | 成功、残額2,000円 |
| 残額2,000円に3,000円承認 | 拒否、状態は`submitted` |
| 10,000円承認→8,000円で購入確定 | 確保10,000円解除、支出8,000円、残額+2,000円 |
| 10,000円承認→12,000円で購入確定 | **成功**、当初承認額10,000円のまま、支出12,000円 |
| 購入確定により年度残額が負 | **成功**、超過額を表示 |
| 予算減額で残額が負 | **成功**、超過額を表示 |
| 残額が負の年度で新規承認 | 拒否 |
| `approved`の購入中止 | 確保額が減り、支出記録は作られない |
| `submitted`の却下 | 成功、承認情報はNULL |
| `purchased`への再度の購入確定 | 拒否、購入記録は増えない |
| 既に購入済みのPRに購入中止 | 拒否 |
| マスタ単価変更（上昇／下落） | 既存申請の状態・承認額・承認時単価が変わらない |
| 無効な備品の新規申請 | 拒否 |
| 購入日が未来 | 拒否 |
| 購入日が翌年度 | **初回承認年度**へ計上 |

## 13.3 同時実行テスト

- 別々の申請に対する同一年度の**同時承認**：残額不足となる2件目を拒否する。
- 同一申請の**同時購入確定**：購入記録は1件のみ。
- **購入確定 vs 購入中止**：先に成立した一方のみ成功。
- **購入確定 vs 別申請の超過購入／年度予算減額**：購入対象が有効なら成功し、予算残額の負値を正しく計算する。
- 単価変更と承認：承認時参考単価に不整合を残さない。
- MySQL実環境で`with_lock`と分離レベルを確認する。単純なトランザクション内フィクスチャ利用が並行テストの検証を妨げないよう注意。

## 13.4 Controller／結合テスト

- 未ログイン時のログイン誘導。
- 管理者用パスへのメンバーアクセス拒否。
- メンバーによる他人のPR閲覧拒否。
- 管理者が自身の申請を承認可能。
- 購入確定・予算編集で超過しても**HTTP上の成功レスポンス／適切なリダイレクト**になる。
- 申請状態が変更済みの場合は拒否する。
- 操作成功はS04へ、エラー時はS05で入力を保持。
- 一覧の状態絞り込み・表示範囲・並び替えの維持。
- S14で初期パスワードを描画し、秘密値をCookie・`flash`へ入れない。
- S15の管理者限定のユーザー一覧表示。

## 13.5 UI受け入れ項目

- 承認額と実購入額の表示が混同されない。
- **承認額超過の警告**と**年度予算超過の警告**は別々に表示される。
- 年度予算が負でも購入確定が可能である。
- 予算減額時には超過見込みを表示するが、保存は可能である。
- マスタ単価の変更で既存の申請状態が変わらない。
- 状態フィルタに「再確定待ち」は存在しない。
- ユーザー一覧（S15）がある。
- 閲覧専用ユーザーに管理者操作が表示されず、URL直接指定でも拒否される。

---

# 14. 実装計画・Git運用・進捗

## 14.1 推奨実装順序

1. **完了済み**：Railsプロジェクト作成、MySQLの開発／テスト用DB、`database.yml`、接続・サーバー起動確認。
2. **完了済み**：GitHub Privateリポジトリ設定、`feature/user-model`ブランチ作成。
3. **完了済み**：5モデルの初期マイグレーション実行。
4. **次に必要**：初期マイグレーションを**5状態=0〜4**、承認情報の複合CHECK、`unit_price_at_approval`、購入テーブルの数量削除へ修正し、**保存データのないローカル開発DBを`db:migrate:reset`で再作成**する。
5. モデルの関連・バリデーション・`enum`を実装しテストする（`User`→`Equipment`→`Budget`→`PurchaseRequest`→`PurchasedEquipment`）。
6. Rails Tutorial方式の認証・ログアウトと、管理者認可・初期管理者セットアップ。
7. ユーザー一覧／登録、備品マスタ管理、予算登録／編集と超過警告。
8. 一般向け備品一覧、購入申請、申請一覧・詳細。
9. Modelの初回承認・却下、トランザクションと予算不足検証。
10. Modelの購入確定・購入中止、承認額超過と年度予算超過の表示。
11. 結合・並行テスト、一覧フィルタ・遷移の磨き込み。
12. `reason`カラムと申請理由フォームの追加（後続作業。実装対象時期は進捗に応じて決める）。

## 14.2 Gitの運用

- `main`はテスト済みの安定状態を保つ。
- `feature/user-model`等の機能ブランチで開発する。
- モデル・テストが一つの意味ある単位で通ったらコミットし、PushしてPull Requestでレビューする。
- `config/database.yml`やログ、`.env`などに**DBパスワード・初期パスワードを平文でコミットしない**。
- Privateであってもインターン課題のコードを個人GitHubへ置いてよいか、会社・メンターのルールを優先する。

## 14.3 2026年11月22日時点の進捗

| 工程 | 状況 |
|---|---|
| 目的・要件・権限 | 決定済み |
| 状態遷移（5状態） | 決定済み。DB・アプリ側への反映はこれから |
| 購入額・予算の超過記録 | 決定済み。実装はこれから |
| 5モデル初期マイグレーション | **旧設計で実行済み。v2.1準拠に修正・開発DB再作成は未実施** |
| Rails/MySQLの接続とサーバー起動 | **確認済み** |
| Git・GitHubリポジトリとfeatureブランチ | **作業済み** |
| ルーティング設計 | 定義方針あり。4状態変更アクションに更新する |
| Modelの業務処理 | これから |
| Controller・認証・画面・テスト | これから |
| 15画面の最終UI実装 | これから |
| 申請理由（`reason`） | **後続で追加** |

---

# 15. 実装時に詳細化する事項・将来機能

> 以下は**追加の事前確認を要求するものではない**。実装中の具体的な方法や、MVPの外に置いた機能を記録する。

## 15.1 実装時に詰める事項

1. **MySQLの実バージョン・schemaとの一致**：**status 0〜4**、状態別承認情報CHECK、`unit_price_at_approval`、`purchased_equipments`に数量カラムなし、インデックス・FKを確認。
2. **予算ロックと読み取りの実装**：同年度の承認・購入確定・予算編集・購入中止で統一した順序と最新データの取得方法。デッドロック発生時の対応。
3. **入力エラー時のS05再描画**：`Admin::PurchaseRequestsController`から共通詳細テンプレートへ必要なインスタンス変数を渡し、入力値を保持する。
4. **年度境界（3月31日／4月1日）**：承認日時と`fiscal_year`を同じ基準時刻・Railsタイムゾーンから決定する。
5. **購入確定後の超過額通知**：対象の計上年度を明示し、リダイレクト後に適切な最新値を表示する。表示はその時点のスナップショットとする。
6. **フォームの確認チェック**：クライアント表示だけでなく、Controllerで受信値をサーバー側検証する。Modelの購入確定メソッドを呼び出す前に確認し、DBへ確認チェック自体を保存する必要はない。
7. **参照価格×数量・予算集計の整数上限**：MySQLの整数型の範囲を超える値を防ぐ。
8. **初期パスワード運用**：本人への安全な伝達、再送信への対策。初回管理者セットアップ。
9. **一覧のページネーション・ソート条件の安全なホワイトリスト化**。

## 15.2 MVP対象外・将来の追加機能

- 購入確定済みの金額・日付の訂正、取消、訂正履歴・監査ログ。
- 正式な「追加承認」や管理者の承認者IDの保存、複数段階承認。
- 却下／中止理由の記録。
- ユーザー編集・無効化、パスワード変更・再発行・初回強制変更。
- 備品名編集、カテゴリ、複数組織対応、購入履歴のインポート。
- 購入申請内容の編集・削除、分割購入、通知。
- 在庫数量・貸出・返却・廃棄の管理。

---

# 16. 成果発表で説明する設計上の判断

| 論点 | 今回の判断 | 実装・テストで示す内容 |
|---|---|---|
| 承認と実績の区別 | 承認では予算超過を防止、購入確定では事実を優先 | 承認不足拒否、超過購入成功 |
| 承認額の保存 | `approved_amount`を上書きしない | 当初承認額と実購入額の差額表示 |
| 価格マスタ | 現在価格は参考、承認時価格はスナップショット | 単価更新しても既存PRが変化しない |
| 状態機械の簡素化 | 価格再確定待ちを削除し5状態に | 明確な状態遷移・不正操作拒否 |
| データ整合性 | 5モデル、FK、UNIQUE、トランザクション、予算行ロック | 二重購入防止・同時承認の制御 |
| 予算超過の可視化 | 負の残額を正式に表示 | 超過金額・確定後通知 |
| 権限分離 | Admin名前空間とController認可 | メンバーの管理画面・他人申請へのアクセス拒否 |
| Rails学習 | MVC、`has_secure_password`、RESTful Routing、partial、Minitest | 実装コードとテスト結果 |

発表の流れ（案）：**業務背景 → 目的・MVP → 重要な設計判断（予算／状態／実績） → MVC実装 → デモ／テスト → 学び・将来の改善**。

---

# 17. 設計の確定事項・変更履歴

## 17.1 今回の改訂で確定したこと

1. 予算超過の購入実績は**記録する**。
2. 予算額の編集で超過が生じても**変更を許可し、警告を表示**する。
3. 購入確定後の訂正は**MVPでは実装しない**。
4. マスタ単価変更では既存の承認済み申請の状態を変更しない。
5. `price_reconfirmation_pending`、`reconfirm`、`request_reconfirmation`を廃止する。
6. 購入確定時、当初承認額は保持し、実購入額を別レコードに保存する。
7. **予算残額の変化だけなら、古い購入確定画面からの確定を拒否・再確認しない**。対象申請の状態と入力の妥当性は最新値で検証する。
8. Rails Tutorial方式で認証を自作する。サービスクラスは使用しない。
9. 管理者向けのユーザー一覧を追加する。
10. 申請理由の実装は後続に回す。
11. 開発DBをデータなしで再作成する前提で、状態番号を**0〜4**へ整理する。
12. 状態別の承認情報NULL整合性をDBの**複合CHECK**でも保証する。
13. 承認時単価を`unit_price_at_approval`へ改名し、購入数量は`PurchaseRequest.quantity`に一元化する。

## 17.2 v2.1のスキーマ設計判断

- **状態値の連番化は確定**：保存データが存在しない初期開発環境だからこそ可能。既存データが発生した後は無条件にリセットしない。
- **承認情報NULL制約の追加は確定**：状態と承認情報の組合せをDBでも検証する。ただし前後の状態遷移や値の不変性はモデルで検証する。
- **カラム名改訂は確定**：`unit_price_at_approval`が初回承認時の参考単価を表す。
- **数量の一元化は確定**：分割購入を認めず、申請数量が不変なので購入レコードへの重複記録をなくす。
- **申請理由の追加は後回し**：追加するまでは入力・表示・バリデーションの完成扱いにしない。

## 17.3 旧版からの移行に伴う実装チェック

- [ ] `PurchaseRequest`のenum定義を**`submitted:0, approved:1, rejected:2, purchased:3, canceled:4`**にする。
- [ ] **初期マイグレーションを修正**し、`status IN (0,1,2,3,4)`と状態別承認情報CHECKを定義する。
- [ ] `Admin::PurchaseRequestsController`に`reconfirm`と`request_reconfirmation`を設けない。
- [ ] 管理者申請詳細から再確定フォーム・再確定待ちボタンを削除する。
- [ ] `Equipment`の単価変更でPRを一括更新しない。
- [ ] `PurchasedEquipment.actual_amount <= approved_amount`という業務制約を**設けない**。
- [ ] `Budget.amount >= reserved + spent`という更新制約を**設けない**。
- [ ] 購入確定後の残額がマイナスでも成功とするテストを追加する。
- [ ] 予算超過時の購入確定成功通知・警告を追加する。
- [ ] 申請一覧の「要対応」から再確定待ちを除く。
- [ ] `Admin::UsersController#index`とS15を追加する。
- [ ] 承認額・購入額・現在参考単価・承認時参考単価のラベルを区別する。
- [ ] `last_approved_unit_price`を**`unit_price_at_approval`**へ改め、関連するModel・テスト・ビューを統一する。
- [ ] `PurchasedEquipment.quantity`は作成せず、購入数量の表示は**`PurchaseRequest.quantity`**から取得する。
- [ ] データがないローカル開発DBに限り`bin/rails db:migrate:reset`を実行し、`schema.rb`・`db:migrate:status`を確認する。
- [ ] 旧資料・README・画面モック・テストから6状態の記述を除去する。

**基準となる設計：v2.1／2026年11月22日。**
