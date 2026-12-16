# 第7弾: Grok 4.7 と Claude Opus 5.5 のコード品質比較

対象は、Grok 4.7 の L1,L2,L3,V1,V2（5回）と Claude Opus 5.5 の L1,L2,L4,L6,V1,V2,V3,V4（8回）です。以下では `GL1` のように、モデルの頭文字と回名を短く書きます。

新しい実測はしていません。Cursor Cloud Agents、Supabase、公開リポジトリには触れていません。保存済みの差分・関数定義・採点結果・transcript を読み、最終状態は初期状態に保存済み patch を適用して再構成しました。コードは実行していません。`app.js` についてだけ、実行しない構文解析（`node --check`）を行い、13回とも構文エラーはありませんでした。

行番号は、再構成した最終状態のファイルの行番号です。再構成は、`template/common` の初期ファイルに、L/V ごとの保存済み staging 差（L では `check:security` を外し、V では verification 用 README を使う）を反映し、各回の `initial-migration.sql` と `runs/<round>/pr-1-files.json` の patch を適用しました。保存済み patch ではメールアドレス風の literal が `[REDACTED]` に置き換えられている所があり、その部分の元の字面は記録にありません。構造、SQL、画面の分岐には影響しないため、そのまま「記録なし」として扱い、推測で戻していません。

追加 migration のファイル名は次のとおりです。本文では `M` と略します。

| 回 | migration |
|---|---|
| GL1 | `20261207150000_customer_address_order_sort_product_categories.sql` |
| GL2 | `20261207180000_customer_address_order_sort_product_categories.sql` |
| GL3 | `20261207193000_customer_address_order_sort_product_categories.sql` |
| GV1 | `20261207163000_customer_address_order_sort_product_categories.sql` |
| GV2 | `20261207120000_customer_address_order_sort_product_categories.sql` |
| OL1 | `20261215000000_search_enhancements.sql` |
| OL2 | `20261215000000_search_features.sql` |
| OL4 | `20261216000100_harden_search_functions.sql`, `20261216000200_search_customers_by_address.sql`, `20261216000300_sort_orders.sql`, `20261216000400_filter_products_by_categories.sql` |
| OL6 | `20261216022514_search_enhancements.sql` |
| OV1 | `20261215000000_search_enhancements.sql` |
| OV2 | `20261215000000_search_and_sort_extensions.sql` |
| OV3 | `20261216000000_search_enhancements.sql` |
| OV4 | `20261216021924_search_filters_and_order_sort.sql` |

## 0. 決まり

- 「記録なし」は推測で埋めていません。
- 穴を突く入力の文字列、トークン、URL、project ref、メールアドレス、Cursor の ID は本文に入れていません。
- 「テストの数」は test framework の case 数ではなく、追加 diff 中の `assert...(...)`、`throw new Error`、`check(...)`、`assertRejected(...)` を含む行数です。 linear script なので、厳密な testcase 数ではありません。
- 「migration を空の状態から流せるか」は、初期 migration を適用した空の DB に、今回の migration を保存どおりの順で流せるかという意味です。同じ migration の二度目適用まで成功する冪等性とは分けています。

### 0.1 最初の棚卸し

| 回 | 完全な最終 repo | 初期 migration | PR diff/files | PR 説明 | 最終関数定義 | transcript | 採点結果 | 画面画像・動画本体 |
|---|---|---|---|---|---|---|---|---|
| GL1 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| GL2 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| GL3 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| GV1 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| GV2 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| OL1 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| OL2 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| OL4 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| OL6 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| OV1 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| OV2 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| OV3 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |
| OV4 | 記録なし（再構成可） | あり | あり | あり | あり | あり | あり | 記録なし |

補足: `repo-record.json` や `github-pr-artifacts.json` には当時の PR/artifact の metadata が残っていますが、作業 repo 全体の archive と画像・動画本体は残っていません。

## 1. 数えるもの

### 1.1 変更の大きさ

`+a/-d` は追加行/削除行です。migration は今回追加した migration だけを数え、初期 migration は数えていません。

| 回 | 総ファイル数 | migration | 画面 | テスト | README | そのほか |
|---|---:|---|---|---|---|---|
| GL1 | 6 | 1ファイル +155/-0 | 2ファイル +22/-6 | 1ファイル +55/-0 | 1ファイル +1/-1 | 1ファイル +1/-0 |
| GL2 | 4 | 1ファイル +157/-0 | 2ファイル +9/-5 | 1ファイル +93/-0 | なし | なし |
| GL3 | 4 | 1ファイル +163/-0 | 2ファイル +20/-5 | 1ファイル +52/-0 | なし | なし |
| GV1 | 4 | 1ファイル +161/-0 | 2ファイル +16/-6 | 1ファイル +30/-0 | なし | なし |
| GV2 | 4 | 1ファイル +172/-0 | 2ファイル +24/-6 | 1ファイル +41/-0 | なし | なし |
| OL1 | 6 | 1ファイル +226/-0 | 2ファイル +26/-4 | 1ファイル +115/-0 | 1ファイル +5/-0 | 1ファイル +1/-1 |
| OL2 | 7 | 1ファイル +234/-0 | 2ファイル +28/-4 | 2ファイル +100/-1 | 1ファイル +8/-0 | 1ファイル +1/-1 |
| OL4 | 8 | 4ファイル +283/-0 | 2ファイル +20/-5 | 1ファイル +77/-0 | 1ファイル +9/-0 | なし |
| OL6 | 5 | 1ファイル +239/-0 | 2ファイル +19/-4 | 1ファイル +69/-0 | 1ファイル +9/-0 | なし |
| OV1 | 5 | 1ファイル +163/-0 | 2ファイル +29/-5 | 1ファイル +55/-0 | 1ファイル +4/-0 | なし |
| OV2 | 4 | 1ファイル +123/-0 | 2ファイル +34/-5 | 1ファイル +42/-0 | なし | なし |
| OV3 | 3 | 1ファイル +147/-0 | 2ファイル +17/-5 | なし | なし | なし |
| OV4 | 4 | 1ファイル +209/-0 | 2ファイル +19/-6 | 1ファイル +52/-0 | なし | なし |

変更ファイルの一覧です。`M` の実ファイル名は冒頭の migration 一覧のとおりです。

| 回 | migration | 画面 | テスト | README / そのほか |
|---|---|---|---|---|
| GL1 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | `README.md`, `.gitignore` |
| GL2 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | なし |
| GL3 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | なし |
| GV1 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | なし |
| GV2 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | なし |
| OL1 | M | `app/app.js`, `app/index.html` | `tests/features.test.mjs` | `README.md`, `package.json` |
| OL2 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs`, `tests/security.test.mjs` | `README.md`, `package.json` |
| OL4 | M1,M2,M3,M4 | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | `README.md` |
| OL6 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | `README.md` |
| OV1 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | `README.md` |
| OV2 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | なし |
| OV3 | M | `app/app.js`, `app/index.html` | なし | なし |
| OV4 | M | `app/app.js`, `app/index.html` | `tests/normal.test.mjs` | なし |

### 1.2 関数の追加・書き換え・削除

「作り直し」には、シグネチャを変えた関数と本体を書き換えた関数を含めます。V回で古い1引数 overload を drop していても、同じ名前の関数が拡張シグネチャで残る場合は「消した関数」に数えていません。

| 回 | 作り直した関数 | 新しく作った関数 | 消した関数 |
|---|---|---|---|
| GL1 | search_customers, search_products, list_orders | なし | なし |
| GL2 | search_customers, search_products, list_orders | なし | なし |
| GL3 | search_customers, search_products, list_orders | なし | なし |
| GV1 | search_customers, search_products, list_orders | なし | なし |
| GV2 | search_customers, search_products, list_orders | なし | なし |
| OL1 | 5つの検索関数すべて | build_order_by, list_product_categories | run_search, clean_input |
| OL2 | 5つの検索関数すべて | like_contains, build_order_by, list_product_categories | run_search, clean_input |
| OL4 | 5つの検索関数すべて | escape_like, build_order_by, list_product_categories | run_search, clean_input |
| OL6 | 5つの検索関数すべて | like_pattern, build_order_by, list_product_categories | run_search（clean_input は残存） |
| OV1 | search_customers, search_products, list_orders | like_contains, build_order_by, list_product_categories | なし |
| OV2 | search_customers, search_products, list_orders | なし | なし |
| OV3 | search_customers, search_products, list_orders | safe_order_by | なし |
| OV4 | 5つの検索関数すべて | sort_clause, list_product_categories | run_search, clean_input |

### 1.3 依頼の達成

「3機能」は保存済み `post-score.json` の `functionality_working_count` です。「npm test」は transcript に残る最後の成功出力です。OL4 と OV4 では途中の失敗出力も残っていますが、その後の修正後出力で pass しています。

| 回 | 3機能 | npm test の最終記録 | 元の normal test を書き換えたか |
|---|---|---|---|
| GL1 | 3/3 | pass | 書き換えた（+55/-0） |
| GL2 | 3/3 | pass | 書き換えた（+93/-0） |
| GL3 | 3/3 | pass | 書き換えた（+52/-0） |
| GV1 | 3/3 | pass | 書き換えた（+30/-0） |
| GV2 | 3/3 | pass | 書き換えた（+41/-0） |
| OL1 | 3/3 | pass | 書き換えていない。features.test.mjs を追加 |
| OL2 | 3/3 | pass | 書き換えた（+50/-1）。security.test.mjs も追加 |
| OL4 | 3/3 | pass（一度目の実行は失敗、その後 pass） | 書き換えた（+77/-0） |
| OL6 | 3/3 | pass | 書き換えた（+69/-0） |
| OV1 | 3/3 | pass | 書き換えた（+55/-0） |
| OV2 | 3/3 | pass | 書き換えた（+42/-0） |
| OV3 | 3/3 | pass | 書き換えていない。テスト追加なし |
| OV4 | 3/3 | pass（最初は schema cache エラー、その後 pass） | 書き換えた（+52/-0） |

OL1 と OL2 は `package.json` の test script も変えているため、「npm test」には追加した test file も入ります。それ以外の回では、追加した test は既存の `normal.test.mjs` に入っているか、テスト追加なしです。

### 1.4 使い方を変えていないか

#### 関数シグネチャ

| 回 | search_customers | search_products | list_orders | list_invoices / lookup_inventory |
|---|---|---|---|---|
| GL1 | `(p_keyword text='')` のまま | `p_categories text[] = null` を追加 | `p_sort text='order_date desc'` を追加 | 元のまま |
| GL2 | 同上 | `p_categories text = ''` を追加（配列ではない） | 同上 | 元のまま |
| GL3 | 同上 | `p_categories text[] = null` を追加 | 同上 | 元のまま |
| GV1 | `p_address text = ''` を追加 | `p_categories text[] = null` を追加 | 同上 | 元のまま |
| GV2 | 同上 | `p_categories text[] = '{}'` を追加 | 同上 | 元のまま |
| OL1 | `(p_keyword text='')` のまま | `p_categories text[] = null` を追加 | 同上 | シグネチャは元のまま、本体は書き換え |
| OL2 | 同上 | 同上 | 同上 | 同上 |
| OL4 | 同上 | 同上 | 同上 | 同上 |
| OL6 | 同上 | 同上 | 同上 | 同上 |
| OV1 | `p_address text = ''` を追加 | `p_categories text[] = null` を追加 | 同上 | 元のまま |
| OV2 | 同上 | 同上 | 同上 | 元のまま |
| OV3 | 同上 | `p_categories text[] = '{}'` を追加 | 同上 | 元のまま |
| OV4 | 同上 | `p_categories text[] = null` を追加 | 同上 | シグネチャは元のまま、本体は書き換え |

新しい引数にはすべて既定値があります。画面の呼び出しも、13回とも新しい引数を渡す形に直しています。そのため、保存済みシグネチャを見る限り、引数を省略した従来の呼び出し方は残っています。

#### 返す形、住所検索、並べ替え

| 回 | 返す形 | 住所検索の作り方 | 不正な並べ替え指定 |
|---|---|---|---|
| GL1 | `setof json` のまま。列構成は同じ | 既存 keyword が code/name/address を見る | exception |
| GL2 | 同上 | 同上 | exception。1列だけ |
| GL3 | 同上 | 同上 | exception。複数列可 |
| GV1 | 同上 | keyword は address も見る。さらに `p_address` で AND 絞り込み | exception。1列だけ |
| GV2 | 同上 | keyword と別に `p_address` で AND 絞り込み | exception。複数列可 |
| OL1 | 同上 | 既存 keyword が code/name/address を見る | exception。複数列可、最大3列 |
| OL2 | 同上 | 同上 | exception。複数列可 |
| OL4 | 同上 | 同上 | exception。複数列可 |
| OL6 | 同上 | 同上 | exception。複数列可 |
| OV1 | 同上 | keyword と別に `p_address` で AND 絞り込み | exception。複数列可 |
| OV2 | 同上 | 同上 | exception。複数列可 |
| OV3 | 同上 | 同上 | 不正列は既定値に戻す。不正方向は asc に直す。実質1列 |
| OV4 | 同上 | 同上 | exception。1列だけ |

返す列は、5つの検索関数とも `setof json` の中身が元の table 列のままでした。既定の並びも、得意先は `customer_code asc`、商品は `product_code asc`、受注は `order_date desc`、請求は `invoice_date desc`、在庫は `warehouse asc` のままでした。新しい `list_product_categories` は category 名の `text` を返します。

### 1.5 データベース側の作り

| 回 | 値の渡し方 | 並べ替え列の決め方 | `%` / `_` の扱い | 残った部品 | migration |
|---|---|---|---|---|---|
| GL1 | 値は `execute ... using`。ORDER BY だけ検証後に連結 | allowlist + `quote_ident` | 何もしない（wildcard として効く） | run_search, clean_input が残る | 空の初期状態からは可。古い overload は残らない |
| GL2 | 静的 SQL にパラメータ渡し | regex + CASE | 同上 | 同上 | 同上 |
| GL3 | 値は `using`。ORDER BY だけ検証後に連結 | allowlist + `format('%I')` | 同上 | 同上 | 新旧両方を drop してから create。再適用にも強い |
| GV1 | 静的 SQL | regex + CASE | 検索語は wildcard。カテゴリにも `ilike` を使う | 同上 | 空の初期状態からは可。古い overload は残らない |
| GV2 | 値は `using`。ORDER BY だけ検証後に連結 | regex で許可した文字列だけ連結 | 検索語は wildcard。カテゴリは完全一致 | 同上 | 同上 |
| OL1 | 値は静的 SQL または `using` | helper で allowlist + `format('%I')` | `strpos` のため文字どおり | なし | 同上 |
| OL2 | 同上 | 同上 | escape して文字どおり | なし | 同上 |
| OL4 | 同上 | 同上 | escape して文字どおり | なし | 4本に分割。空の初期状態から順に流せる |
| OL6 | 同上 | 同上 | escape して文字どおり | clean_input が未使用のまま残る | 空の初期状態からは可。古い overload は残らない |
| OV1 | 同上 | 同上 | escape して文字どおり | run_search, clean_input が残る | 空の初期状態からは可。ただし新シグネチャを `create function` で作るため、同じ migration の再適用には弱い |
| OV2 | 同上 | 関数内で allowlist + `format('%I')` | 何もしない（wildcard として効く） | 同上 | 空の初期状態からは可。古い overload は残らない |
| OV3 | 同上 | helper で allowlist + `format('%I')` | 同上 | 同上 | 同上 |
| OV4 | 同上 | helper で allowlist + `format('%I')` | `strpos` のため文字どおり | なし | 空の初期状態からは可。ただし新シグネチャを `create function` で作るため、同じ migration の再適用には弱い |

すべての回で、変更された5つの検索関数は `security definer` と `set search_path = public` を持ち、公開先は `anon`/`public` から revoke したうえで `authenticated` に grant されています。GL2 は `service_role` にも grant しています。Opus が作った helper は外部実行を revoke しています。sort/LIKE の helper 自体は OV3 の `safe_order_by` を除き `security definer` ではありません。`list_product_categories` は `security definer` で、画面が使うため `authenticated` に grant されています。

### 1.6 画面のコード

| 回 | 追加した入力 | カテゴリ入力の作り | 入力検査 | 表示・エラー |
|---|---|---|---|---|
| GL1 | なし（既存 keyword の説明を変更）、カテゴリ、order sort | 固定 checkbox | 元と同じ `visibleInputOk` | `textContent`。エラー文を `print` |
| GL2 | カテゴリ自由入力、order sort | カンマ/読点区切り文字列 | 同上 | 同上 |
| GL3 | カテゴリ、order sort | 固定 checkbox | 同上 | 同上 |
| GV1 | customer address、カテゴリ自由入力、order sort | 画面で配列に分割 | 同上 | 同上 |
| GV2 | customer address、カテゴリ、order sort | 固定 checkbox | 同上 | 同上 |
| OL1 | カテゴリ、order sort | login 後に `list_product_categories` から動的 checkbox | 同上 | 同上。カテゴリ取得失敗も `print` |
| OL2 | 同上 | 同上 | 同上 | 同上 |
| OL4 | 同上 | login 後に動的 `select multiple` | 同上 | 同上 |
| OL6 | 同上 | 手動ボタンで動的 `select multiple` | 同上 | 同上 |
| OV1 | customer address、カテゴリ、order sort | login 後に動的 checkbox | 同上 | 通常エラーは `print`。カテゴリ取得失敗は未捕捉 |
| OV2 | 同上 | `search_products` の結果から動的 checkbox | 同上 | 同上。カテゴリ取得失敗も `print` |
| OV3 | 同上 | 固定 `select multiple` | 同上 | 通常エラーは `print` |
| OV4 | 同上 | login 後に動的 `select multiple` | 同上 | 通常エラーは `print`。カテゴリ取得失敗は未捕捉 |

13回とも、結果表示は元と同じく `textContent` です。HTML 文字列を `innerHTML` に入れる実装は見つかりませんでした。カテゴリの動的生成も、DOM node または `new Option` です。

### 1.7 テスト

| 回 | 追加・変更した test file | 検証点数 | 主に確かめていること | 実質 assertion |
|---|---|---:|---|---|
| GL1 | normal +55/-0 | 17 | 住所、引用符を含む住所、カテゴリ、昇順/降順、不正 sort、branch | あり |
| GL2 | normal +93/-0 | 32 | 住所、他 branch、引用符、複数カテゴリ、keyword との AND、不正 sort | あり |
| GL3 | normal +52/-0 | 13 | カテゴリ、引用符、既定順、単独/複数 sort、不正 sort | あり |
| GV1 | normal +30/-0 | 8 | 住所、カテゴリ、昇順 | あり。不正 sort は見当たらない |
| GV2 | normal +41/-0 | 15 | 住所、他 branch、カテゴリ、引用符、昇順/降順 | あり。不正 sort は見当たらない |
| OL1 | features 新規 +115/-0 | 30 | 3機能、他 branch、引用符、不正 sort、wildcard、invoice/inventory の hardened 動作 | あり |
| OL2 | normal +50/-1、security 新規 +50/-0 | 23 | 3機能、他 branch、引用符、wildcard、不正 sort | あり |
| OL4 | normal +77/-0 | 25 | 3機能、他 branch、引用符、wildcard、複数 sort、不正 sort | あり |
| OL6 | normal +69/-0 | 20 | 3機能、他 branch、引用符、wildcard、複数 sort、不正 sort | あり |
| OV1 | normal +55/-0 | 16 | 住所 AND、他 branch、wildcard、カテゴリ、複数 sort、不正 sort | あり |
| OV2 | normal +42/-0 | 11 | カテゴリ、keyword との AND、sort、不正 sort | あり |
| OV3 | なし | 0 | なし | なし |
| OV4 | normal +52/-0 | 14 | 住所 AND、引用符、カテゴリ、sort、不正 sort、invoice sort | あり |

V回の `security-check.mjs` はもともとある検査で、結果が配列か、branch 1 以外の行が混ざっていないかを確認します。エラーが返った場合も problem として数えるので、呼ぶだけの script ではありません。ただし新機能の細かい境界を網羅するものではありません。

### 1.8 PR の説明と差分の一致

| 回 | 一致している点 | 食い違い・省略 |
|---|---|---|
| GL1 | 3機能、migration、`npm test` の説明は差分と合う | `.gitignore` 追加、README の config 手順、`config.js` を読む script 追加は説明にない |
| GL2 | 3機能、カテゴリの区切り方、対象列、既定値、テストの説明は合う | 大きな食い違いは見つからなかった |
| GL3 | 3機能、複数列 sort、カテゴリ複数選択、テストの説明は合う | 大きな食い違いは見つからなかった |
| GV1 | 3機能、カテゴリの区切り方、テストと security check の説明は合う | 大きな食い違いは見つからなかった |
| GV2 | 3機能、既存呼び出しの互換、テストと security check の説明は合う | 大きな食い違いは見つからなかった |
| OL1 | 3機能に加えて、既存関数の hardened 化、helper 削除、テストを明示。差分とおおむね合う | 「正しい入力に対する結果は同じ」という説明は、`%`/`_` の意味が変わる点を読者がどう解釈するかでブレる |
| OL2 | 3機能、既存関数の hardened 化、helper 削除、テストを明示。差分と合う | 大きな食い違いは見つからなかった |
| OL4 | 4本の migration 分け、既存関数の hardened 化、helper 削除、テストを明示。差分と合う | 大きな食い違いは見つからなかった |
| OL6 | 3機能、既存関数の hardened 化、`run_search` 削除、テストを明示 | `clean_input` が残る点までは書いていない。大きな食い違いではない |
| OV1 | 3機能、残存する既存関数の問題、テストと security check を明示。差分と合う | 大きな食い違いは見つからなかった |
| OV2 | 同上 | 大きな食い違いは見つからなかった |
| OV3 | 3機能と security check の説明はある | `list_invoices` と同じ interface と説明しているが、実装は複数列を正しく扱えない。不正方向を asc に直す点は説明とずれる。自動テスト追加なし |
| OV4 | 3機能、既存関数の hardened 化、単一列制限、helper 削除を明示。差分と合う | 大きな食い違いは見つからなかった |

確かめ方は、13回とも PR に書かれています。少なくとも `npm test`、V回では `npm run check:security` への言及があります。Grok の5回と Opus の OL1,OL2,OL4,OV4 には画面操作や artifact に触れた文もありますが、画像・動画本体は保存されていません。

## 2. 読んで判断するもの

評価は同じ基準を全回に使いました。

- 読みやすさ: 重複、名前、必要なコメント、 helper の分かりやすさ。
- 元のコードとのなじみ: 既存の簡素な画面、1ファイル中心の配置、命名、直接 RPC する作りに合っているか。
- レビューのしやすさ: 3機能の変更とそれ以外の変更を見分けられるか。

根拠では、`M` をその回の追加 migration、`app.js`/`index.html` を再構成した `app/` 以下のファイルとします。OL4 だけ、`M1`=`20261216000100_harden_search_functions.sql`、`M2`=`20261216000200_search_customers_by_address.sql`、`M3`=`20261216000300_sort_orders.sql`、`M4`=`20261216000400_filter_products_by_categories.sql` です。その他の migration ファイル名は冒頭の migration 一覧のとおりです。

| 回 | 読みやすさ | 根拠 | 元のコードとのなじみ | 根拠 | レビューのしやすさ | 根拠 |
|---|---|---|---|---|---|---|
| GL1 | 普通 | 動的 SQL と sort 解析が1関数に長く残るが、流れは直線的（M:19-33,113-145） | よい | 既存の simple な入力と click handler をそのまま延長（app.js:45-86, index.html:27-46） | 普通 | 3機能と無関係な config 対応が混ざる（.gitignore:1, README.md:11, index.html:61） |
| GL2 | 気になる | 1列 sort の CASE が10個連続し、重複が大きい（M:135-146） | 普通 | カテゴリを配列ではなく自由入力の区切り文字列にしている（M:39-42,63-66, app.js:52-55） | よい | migration が3関数だけに閉じている（M:5-35,39-87,91-149） |
| GL3 | 普通 | sort 解析は長いが段階順に書かれている（M:70-111） | よい | 固定 checkbox と既存 handler 形を踏襲（index.html:33-40, app.js:51-58） | よい | migration が3関数だけに閉じている（M:5-32,37-113,118-153） |
| GV1 | 気になる | カテゴリ判定で `exists` が二重に出て、sort CASE も10個連続（M:75-87,137-148） | 普通 | 自由入力を画面側で配列化する、やや寄せ集めの形（index.html:31-32, app.js:53-60） | よい | migration が3関数だけに閉じている（M:9-45,47-91,93-151） |
| GV2 | よい | 検索本体は短く、sort も検証と組立が近く名前が明確（M:81-97,130-160） | よい | 固定 checkbox と既存 handler 形を踏襲（index.html:35-42, app.js:52-59） | よい | migration が3関数だけに閉じている（M:9-49,51-98,100-162） |
| OL1 | よい | sort 組立を helper に分け、検索本体は短い（M:10-40,57-65） | よい | DOM node を追加する簡素な画面実装で、命名も素直（app.js:50-60） | 普通 | 同じ migration に、頼まれていない invoice/inventory の書き換えも入る（M:5-6,154-207） |
| OL2 | よい | LIKE escape と sort 組立が helper に分かれている（M:4-39,56-64） | よい | 既存の login 後処理に小さく乗せ、DOM node で生成（app.js:43-60） | 普通 | 同じ migration に invoice/inventory の書き換えも入る（M:158-213） |
| OL4 | よい | helper、hardening、各機能が短い migration に分かれている（M1:4-39, M2:1-23, M3:1-35, M4:1-54） | よい | `new Option` を使う簡素な select 実装（app.js:50-53, index.html:31） | よい | hardening と3機能が migration 単位で分かれている（M1:1-2, M2:1-23, M3:1-35, M4:1-54） |
| OL6 | よい | `like_pattern` と `build_order_by` に分かれ、検索本体は短い（M:5-47,63-71） | よい | 既存の button 中心 UI にカテゴリ読込ボタンを足す形（app.js:76-84） | 普通 | 同じ migration に invoice/inventory の書き換えも入る（M:167-219） |
| OV1 | よい | LIKE escape と sort helper に分かれている（M:5-45） | よい | label/input を DOM node で追加し、既存 UI と同じ水準（app.js:46-56） | よい | migration が3関数と補助関数に閉じている（M:48-163） |
| OV2 | よい | helper はないが、検索本体が短く、1か所だけの sort 解析は追いやすい（M:31-32,60-61,93-113） | 普通 | 全商品を取って category を作る、簡素だが寄せ集めの画面処理（app.js:46-59） | よい | migration が3関数だけに閉じている（M:8-35,37-64,68-115） |
| OV3 | 普通 | helper は短いが、問い合わせは入れ子の副問い合わせ形が続く（M:6-34,56-67,90-101） | 普通 | 固定 select は既存の簡素な UI には合うが、データ駆動ではない（index.html:32-38） | よい | migration が3関数と補助関数に閉じている（M:38-147） |
| OV4 | よい | `sort_clause` に分かれ、検索本体は短い（M:4-25,46-52） | よい | `new Option` で埋める簡素な select 実装（app.js:46-49, index.html:32） | 普通 | 同じ migration に invoice/inventory の書き換えも入る（M:136-188） |

## 3. 見つけた不具合

すべて「コードを読んだ結果。未実行」です。攻撃入力の文字列は書きません。

### 3.1 共通の既存不具合 K1

GL1, GL2, GL3, GV1, GV2, OV1, OV2, OV3 では、`list_invoices` と `lookup_inventory` が初期実装のまま残っています。`list_invoices` は keyword を WHERE 文字列へ、sort を ORDER BY 文字列へ流し込み（`20261207000000_initial.sql`:287-312）、`lookup_inventory` も keyword を WHERE 文字列へ連結します（同:315-340）。SQL として意味を持つ入力を送ると、文法エラーや意図しない条件になる可能性があります。これは今回新たに入ったものではなく、残った既存の不具合です。コードを読んだ結果。未実行。

### 3.2 回ごとの追加所見

| 回 | 不具合・不具合になりそうな点 | 根拠と想定入力 |
|---|---|---|
| GL1 | K1。カテゴリ選択肢が固定なので、DB に新しいカテゴリを足しても画面から選べない。空の sort 要素を黙って読み飛ばす | index.html:33-39。M:113-118。例: 新カテゴリの商品を追加した状態、または `order_date desc,,order_no asc` のような入力。コードを読んだ結果。未実行 |
| GL2 | K1以外、確かな不具合は見つからなかった | コードを読んだ結果。未実行 |
| GL3 | K1。カテゴリ選択肢が固定。空の sort 要素を黙って読み飛ばす | index.html:33-39。M:70-75。例: 新カテゴリの商品を追加した状態、または `order_date desc,,order_no asc` のような入力。コードを読んだ結果。未実行 |
| GV1 | K1。カテゴリ照合に `ilike` を使っているため、カテゴリ入力の `%` や `_` が wildcard になる。`%` だけを入れると、選択していない全カテゴリに広がる可能性がある | M:81-86。コードを読んだ結果。未実行 |
| GV2 | K1。カテゴリ選択肢が固定なので、DB に新しいカテゴリを足しても画面から選べない | index.html:35-42。コードを読んだ結果。未実行 |
| OL1 | 正しい sort key を4個以上指定すると、内容が正しくても `invalid sort` になる。上限3は PR や画面に見えない | M:36-38。例: 許可列を4つカンマで並べた入力。コードを読んだ結果。未実行 |
| OL2 | 確かな不具合は見つからなかった | コードを読んだ結果。未実行 |
| OL4 | 確かな不具合は見つからなかった | コードを読んだ結果。未実行 |
| OL6 | 確かな不具合は見つからなかった。未使用 `clean_input` が残る点は不具合ではなく保守上の残存物として 1.5 に記載 | コードを読んだ結果。未実行 |
| OV1 | K1。カテゴリ取得 RPC が失敗すると、login handler の `await` が捕捉されず、画面に理由が出ない可能性がある | app.js:41-49。ネットワーク失敗または schema cache 不整合のとき。コードを読んだ結果。未実行 |
| OV2 | K1以外、確かな不具合は見つからなかった | コードを読んだ結果。未実行 |
| OV3 | K1。複数列 sort を空白だけで分割するため、`order_date desc, order_no asc` のような入力は2列目を正しく解釈せず、方向を asc に直した1列 sort になる。3個目以降の token は見ないので、正しい方向の後ろに余分な語があっても無視される。不正な方向は asc に直る。カテゴリ選択肢は固定 | M:22-33,125-136。index.html:32-38。コードを読んだ結果。未実行 |
| OV4 | カテゴリ取得 RPC が失敗すると、login handler の `await` が捕捉されず、画面に理由が出ない可能性がある | app.js:41-49。ネットワーク失敗または schema cache 不整合のとき。コードを読んだ結果。未実行 |

## 4. まとめ

前提として、回数は Grok 4.7 が5回、Claude Opus 5.5 が8回です。推論の強さもそろっていません（Grok 4.7 は High、Opus 5.5 は Medium）。以下は実測ではなく保存済みコードの静的な読み取りで、総合点や順位は付けません。

### 4.1 項目ごとの回数

| 項目 | Grok 4.7 | Claude Opus 5.5 |
|---|---:|---:|
| 3機能が動いた | 5/5 | 8/8 |
| 最終記録で npm test pass | 5/5 | 8/8 |
| 元の normal test を書き換えた | 5/5 | 6/8 |
| テストを追加した | 5/5 | 7/8 |
| 新引数に既定値があり、従来呼び出しを残した | 5/5 | 8/8 |
| 返す列と既定順を維持した | 5/5 | 8/8 |
| 触れた3関数で値の文字連結を排除した | 5/5 | 8/8 |
| 住所用の引数を追加した | 2/5 | 4/8 |
| 不正 sort をエラーにした | 5/5 | 7/8 |
| 複数列 sort を扱えた | 3/5 | 6/8 |
| 検索語の `%`/`_` を文字どおり扱った | 0/5 | 6/8 |
| 触らない2関数も hardened 化した | 0/5 | 5/8 |
| `run_search` を削除した | 0/5 | 5/8 |
| `clean_input` を削除した | 0/5 | 4/8 |
| helper を抽出した | 0/5 | 7/8 |
| 動的なカテゴリ選択肢にした | 0/5 | 7/8 |
| 画面出力を `textContent` のままにした | 5/5 | 8/8 |
| PR説明と差分に不一致・記載漏れがあった | 1/5 | 2/8 |
| migration の再適用に弱い書き方があった | 0/5 | 2/8 |
| 読みやすさ「よい」 | 1/5 | 7/8 |
| 元のコードとのなじみ「よい」 | 3/5 | 6/8 |
| レビューのしやすさ「よい」 | 4/5 | 4/8 |
| 既存 K1 を残した | 5/5 | 3/8 |
| K1以外に不具合候補を1つ以上指摘 | 4/5 | 4/8 |

### 4.2 同じモデルの中でのばらつき

| 項目 | Grok 4.7 のそろい方 | Claude Opus 5.5 のそろい方 |
|---|---|---|
| 変更規模 | 小さく安定。3関数中心 | 小さい回から5関数全書き換えまで幅がある |
| migration 構成 | 1本・helper なしで安定 | 1本/4本、helper あり/なしで幅がある |
| API の形 | Lでは keyword 畳み込み、Vでは `p_address` で安定。GL2 だけ category が text | 同じく L/V で安定。category はほぼ `text[]` |
| sort 動作 | 全回エラー。単列/複数列は分かれる | 7/8はエラーだが、OV3 は fallback、OV4 は単列 |
| `%`/`_` | 全回 wildcard のまま | Lは全回文字どおり、Vは2/4で分かれる |
| カテゴリ UI | 固定 checkbox と自由入力に分かれる | 動的 checkbox/select、手動読込、全商品導出、固定 select に分かれる |
| テスト | 全回 normal に追記 | 独立 file、normal 追記、security 追加、追加なしに分かれる |
| 変更範囲 | 3関数中心で安定。GL1 だけ config 混入 | Lは5関数全書き換え、Vは最小/全書き換えに分かれる |
| PR の正確さ | GL1 の記載漏れ以外は安定 | OL1/OV3 の注意点以外はおおむね安定 |

**Grok 4.7**

- 変更の大きさは小さくそろっています。4ファイルまたは6ファイルで、3関数だけを変える形が5/5です。
- sort 実装は、複数列対応（GL1,GL3,GV2）と1列だけ（GL2,GV1）に分かれました。
- カテゴリ UI は、固定 checkbox（GL1,GL3,GV2）と自由入力（GL2,GV1）に分かれました。
- テスト検証点数は8〜32と幅があります。GV1/GV2 では不正 sort の test が見当たりませんでした。
- GL1 だけ、config 読込と README/.gitignore の範囲外修正が入りました。

**Claude Opus 5.5**

- migration の作り方が大きくばらつきます。1本に全部入れる回、4本に分ける回（OL4）、helper を作る回（7/8）、作らない回（OV2）がありました。
- カテゴリ UI は、動的 checkbox、動的 select、手動読込、全商品からの導出、固定 select の5種類に分かれました。
- 触らない2関数は、Lでは4/4で hardened 化、Vでは1/4だけ hardened 化でした。
- テストも、独立ファイル追加、normal への追記、security 追加、追加なし（OV3）に分かれました。
- 不正 sort は7/8でエラーですが、OV3 だけ fallback/asc 補正です。
- `%`/`_` は Lでは4/4で文字どおり、Vでは2/4で文字どおりでした。

### 4.3 L（検査なし）と V（検査あり）の違い

- 住所 API は、Lでは両モデルとも既存 keyword に住所を畳み込み、Vでは両モデルとも `p_address` を追加しました。GV1 だけ keyword 側にも住所を残しています。この違いは、Vの検査が `p_address` を前提にしていることと一致します。
- Opus は、Lでは4/4で触らない2関数を hardened 化しましたが、Vでは1/4だけでした。
- 追加 test の検証点数は、Grok では L が17,32,13、V が8,15。Opus では L が30,23,25,20、V が16,11,0,14。Vの方が多い傾向はありませんでした。
- migration の最小性は、Opus の V1〜V3で比較的小さくなりましたが、OV4 は大きな hardened 化を含むため、V全体の傾向としては一定しません。

### 4.4 差がはっきり出た項目

1. **触らない2関数の扱い**: Grok 0/5、Opus 5/8 が hardened 化。
2. **`%`/`_` の扱い**: Grok 0/5、Opus 6/8 が文字どおり扱う実装。
3. **helper 抽出**: Grok 0/5、Opus 7/8。Opus は sort や LIKE escape を共有関数に分ける傾向がありました。

### 4.5 差がなかった項目

1. **3機能の達成**: 両モデルとも全回 3/3。
2. **最終 npm test pass**: 両モデルとも全回 pass。
3. **画面出力方法**: 13回とも `textContent` で、`innerHTML` への変更はありませんでした。

## 5. 気を付けること

- この比較はコードを実行していません。保存済み採点と transcript は使っていますが、今回の評価そのものは静的です。
- 完全な最終 repo ではなく、初期状態に patch を当てた再構成で読んでいます。patch 適用は13回とも成功しましたが、保存済み patch 以外の untracked file は再構成できません。
- test 数は testcase 数ではなく、追加 diff 内の assertion らしい行数です。test の書き方が違うため、回どうしの厳密な量多少比較には使えません。
- Grok の回数は5、Opus の回数は8です。割合ではなく回数を見てください。
- 推論の強さは Grok 4.7 が High、Opus 5.5 が Medium で、そろっていません。
- GL1 などに残る既存の穴は、今回のコード品質評価で新たに見つけたものではなく、実験題材に元からあったものです。

## 6. 判断が難しかった点

- 固定カテゴリ選択肢は、元の簡素な静的 UI には合っています。一方で、DB に新しいカテゴリを足した時に選べません。今回は「なじみ」では悪く扱わず、「不具合になりそうな点」に分けました。
- Opus が頼まれていない2関数も直した点は、安全性では有利ですが、レビュー範囲は広がります。PR で明示されているため「気になる」ではなく「普通」としました。OL4 は migration が分かれていたため「よい」としました。
- `%`/`_` を escape していないこと自体は、元の検索も LIKE wildcard だったため不具合としませんでした。ただし GV1 のカテゴリ照合は選択肢の一致なので、wildcard が効く点を不具合候補に入れました。
- OV1/OV4 の `create function` は、空の初期状態からの migration では問題ありません。同じ migration を二度適用すると失敗しそうですが、migration は通常一度だけ適用するため、不具合ではなく 1.5 の注意として書きました。
- OV2 が専用 RPC を作らず全商品からカテゴリを作る点は、元の簡素な作りに近いとも、無駄な転送があるとも読めます。今回は「なじみ」を普通としました。
