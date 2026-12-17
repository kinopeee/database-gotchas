# lesson7 コード品質 追補2: 読みやすさ・保守のしやすさ・不要なコード

保存済みの migration、画面コード、テスト、PR 説明だけを読んだ静的な確認です。新しい実測、実行役、Supabase、コード実行は使っていません。行番号は、保存済み差分から再構成した最終状態のファイルに付けたものです。

対象は Grok 4.7 の GL1, GL2, GL3, GV1, GV2 と、Claude Opus 5.5 の OL1, OL2, OL4, OL6, OV1, OV2, OV3, OV4 です。

## 1. 不要なコード（slop）

数え方の共通ルール:

- その回の PR で足された行だけを対象にしました。元からあった行は数えません。
- 数は「独立した事例の数」です。同じ重複グループが3か所にあっても1と数えます。
- 迷ったものは数に入れず、表のあとに挙げました。

種類ごとの基準:

- a. 直後のコードを読めば分かる事実だけを言い直しているコメントを数えました。機能の意図、契約、理由を説明するコメントは数えません。`a/コメント総数` で示します。
- b. 最終状態の同じファイル内で一度も参照されない、追加された変数・関数・引数・importを数えました。
- c. SQL/JSの実行処理として5行以上がほぼ同じ形で2か所以上にあるグループを数えました。関数ヘッダの `returns` や `security definer` だけの重複は数えません。
- d. 直前の分岐や既定値補正で到達できない状態を、もう一度検査しているものを数えました。
- e. 例外を捕まえて何もしない、または理由を示さず失敗を既定値へ隠すものを数えました。利用者やテストにエラーを表示するものは数えません。
- f. 依頼の3機能と穴の修正のどちらにも必要ない変更グループを数えました。追加機能の使い方を説明する README や、追加テストを実行する package.json の変更は数えません。
- g. TODO/FIXME、コメントアウトされた実行コード、デバッグ用出力を数えました。既存テストと同じ「成功しました」出力は数えません。
- h. 同じ回の追加物の中で、コメントや説明文の言語、命名規則が途中で切り替わっているものを数えました。

| 回 | a/コメント総数 | b | c | d | e | f | g | h |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| GL1 | 0/2 | 0 | 1 | 0 | 0 | 1 | 0 | 0 |
| GL2 | 0/3 | 0 | 2 | 0 | 0 | 0 | 0 | 0 |
| GL3 | 0/3 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| GV1 | 0/3 | 0 | 2 | 0 | 0 | 0 | 0 | 0 |
| GV2 | 0/3 | 0 | 1 | 1 | 0 | 0 | 0 | 0 |
| OL1 | 0/13 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| OL2 | 0/4 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| OL4 | 0/4 | 0 | 4 | 0 | 0 | 0 | 0 | 1 |
| OL6 | 1/7 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| OV1 | 0/4 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| OV2 | 0/4 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| OV3 | 3/7 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| OV4 | 0/4 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |

内訳:

- c は、全回に共通して、営業所確認と `not authorized` 例外の5行組が複数関数に繰り返されています。GL2/GV1 はこれに加えて、並べ替え列ごとの CASE 式の繰り返しがあります。OL4 はさらに、分割 migration の中で `search_customers`、`search_products`、`list_orders` の大きな関数本体が2回ずつ書かれているので3件を加えました。
- d は GV2 の `cardinality(v_terms) = 0` 検査です。空の指定は先に既定値へ置き換えられ、空の要素は直前の分岐で例外になるため、この条件には到達しないと読みました。
- f は GL1 の `config.js` 読み込み仕組み、`.gitignore`、README の設定変更をまとめた1件です。3機能にも穴の修正にも必要ではありませんでした。
- h は OL4 で、migration コメントが英語、README と画面が日本語のままだった点を1件としました。

数に入れなかった、迷った例:

- 認証確認の繰り返しは、関数ごとに必要な防御でもあります。c の定義には合うため数えましたが、「不要」とまでは言い切れません。
- OL4 の関数再定義は、migration を機能ごとに分ける意図的な構成とも読めます。ただし差分レビューでは同じ本体を二度読むので、c に入れました。
- OV3 の `v_column is null or v_column = ''` は、空文字列を分割したときの PostgreSQL の正確な挙動を実行せずに確かめられないため、d に入れませんでした。
- OL1/OL2 の追加テスト末尾にある `console.log` は、元の `normal.test.mjs` にある成功表示と同じ役割なので、g に入れませんでした。
- Opus の README 追加は、今回の機能の指定方法を説明しているため、f には入れませんでした。

### PR 説明

文字数の基準: Cursor のPR本文マーカーの内側から、リンク先URLとHTMLタグと空白を除いた「見える説明文」の文字数です。食い違いは、差分または保存済み記録と矛盾する文だけを数え、記載漏れは数えません。繰り返しは、同じ内容の文が説明として重複しているものだけを数え、概要と確認欄に同じ機能名が出るだけでは数えません。

前回の報告との数え方の違い: 前回は「実際と合わない文」に加えて重要な記載漏れも食い違いとして数えましたが、今回は差分と矛盾する肯定的な文だけを数え、記載漏れは別扱いにしています。

| 回 | 文字数 | 差分に対応しない文 | 同じ内容の繰り返し |
|---|---:|---:|---:|
| GL1 | 448 | 0 | 0 |
| GL2 | 598 | 0 | 0 |
| GL3 | 372 | 0 | 0 |
| GV1 | 435 | 0 | 0 |
| GV2 | 707 | 0 | 0 |
| OL1 | 1348 | 1 | 0 |
| OL2 | 1258 | 0 | 0 |
| OL4 | 1664 | 1 | 0 |
| OL6 | 1076 | 0 | 0 |
| OV1 | 1384 | 0 | 0 |
| OV2 | 1212 | 0 | 0 |
| OV3 | 881 | 1 | 0 |
| OV4 | 1489 | 0 | 0 |

食い違いの内訳:

- OL1: 「正しい入力に対する返却形式と結果は従来と同じ」と書いていますが、`%` と `_` を文字どおり扱う変更があり、これらの文字を含む正しい入力では結果が変わります。
- OL4: 同じく「正しい入力に対する結果は変わりません」と書いていますが、LIKE の `%` と `_` をエスケープする変更で結果が変わります。
- OV3: 「`list_invoices` と同じインターフェース」と書いていますが、実装は複数列指定を同じようには解釈せず、不正な方向もエラーではなく `asc` へ直します。

記載漏れ（数には入れていません）:

- GL1 は `config.js` 仕組みの追加をPR説明に書いていませんでした。
- OL1 は `%`/`_` の挙動変化を明確に書いていませんでした。
- OV3 は複数列指定と不正方向の実際の扱いを明確に書いていませんでした。

## 2. 保守のしやすさ

基準:

- ファイル数・箇所数は、画面と migration の本番コードだけを対象にしました。テストは別表で扱います。
- 「箇所」は、同じファイル内でも別々に直す必要がある論理上の場所です。例えば、列名の検証リストと CASE 式の両方を直す場合は2箇所です。
- C は5関数それぞれの主な検索語・状態入力を対象にし、V方式の住所入力は同じ関数内の追加入力として扱いました。すでに trim/btrim されている関数は0としました。
- D の「同じ決まり」は、列名の許可リスト検証・方向検証・既定値の扱いという仕組みが同じことと読みました。受注と請求で許可する列自体が違うのは当然として扱いました。

| 回 | A: 列追加（ファイル/箇所） | B: カテゴリ追加（ファイル/箇所） | C: 空白除去（ファイル/箇所） | D: 請求へ同じ決まり（ファイル/箇所） |
|---|---:|---:|---:|---:|
| GL1 | 1/1 | 1/1 | 1/2 | 1/1 |
| GL2 | 1/2 | 0/0 | 2/5 | 1/1 |
| GL3 | 1/1 | 1/1 | 2/5 | 1/1 |
| GV1 | 1/2 | 0/0 | 1/2 | 1/1 |
| GV2 | 1/2 | 1/1 | 2/3 | 1/1 |
| OL1 | 1/1 | 0/0 | 0/0 | 0/0 |
| OL2 | 1/1 | 0/0 | 0/0 | 0/0 |
| OL4 | 1/1 | 0/0 | 4/5 | 0/0 |
| OL6 | 1/1 | 0/0 | 1/5 | 0/0 |
| OV1 | 1/1 | 0/0 | 2/5 | 1/1 |
| OV2 | 1/1 | 0/0 | 2/5 | 1/1 |
| OV3 | 1/1 | 1/1 | 2/5 | 1/1 |
| OV4 | 1/1 | 0/0 | 0/0 | 0/0 |

補足:

- A は、Grok でも Opus でも migration 1ファイルです。違いは箇所数で、GL2/GV1/GV2 は列名を検証する場所と並べ替えへ写す場所の両方を直します。Opus は全回、列リスト1箇所でした。
- B は、自由入力の GL2/GV1 と、カテゴリを動的に作る Opus の7回は0です。固定の選択肢を画面へ書いた GL1/GL3/GV2/OV3 は `index.html` の1箇所を直します。
- C は、OL1/OL2/OV4 ではすでに全関数で trim/btrim 済みだったため0です。OL4/OL6 は5関数を書き直していますが trim はなく、OV1/OV2/OV3 は触った3関数にも trim がなく、元の2関数にもありません。
- D は、OL1/OL2/OL4/OL6/OV4 では受注と請求が同じ検証部品または同じ構造を使っているため0です。

### 許可リスト・定数の重複と関数の大きさ

許可リストの基準: SQLと画面の本番コードにある、受注の並べ替え可能列または商品カテゴリ選択肢の一覧です。READMEとテストは数えません。自由入力でカテゴリ一覧がない場合は0です。

| 回 | 名前付き関数の数 | 最長関数（行） | 中央値（行） | 受注sort列リストの箇所 | カテゴリリストの箇所 |
|---|---:|---:|---:|---:|---:|
| GL1 | 12 | 60 | 6 | 1 | 1 |
| GL2 | 14 | 59 | 5.5 | 2 | 0 |
| GL3 | 12 | 77 | 6 | 1 | 1 |
| GV1 | 12 | 59 | 6 | 2 | 0 |
| GV2 | 12 | 63 | 6 | 2 | 1 |
| OL1 | 20 | 32 | 7.5 | 1 | 0 |
| OL2 | 21 | 32 | 8 | 1 | 0 |
| OL4 | 23 | 30 | 9 | 1 | 0 |
| OL6 | 19 | 32 | 8 | 1 | 0 |
| OV1 | 16 | 32 | 7 | 1 | 0 |
| OV2 | 14 | 48 | 6 | 1 | 0 |
| OV3 | 12 | 32 | 6 | 1 | 1 |
| OV4 | 18 | 28 | 6 | 1 | 0 |

関数の数え方: 追加 migration 内のSQL関数と、最終状態の `app.js`・変更テストにある名前付きJS関数です。無名のイベントハンドラは数えていませんが、オブジェクトの `customers()` のような名前付きメソッドは数えています。OL4 は migration 分割で同じ関数名の再定義も数えに入るため大きくなります。

### 追加テストが A〜D で壊れるか

基準: 「壊れる」は、変更後に今の期待値どおりではなくなり、テストを直す必要があることです。B は営業所1の商品に新しいカテゴリの行が増える場合と仮定しました。D は列リスト自体は関数ごとに違ってよいという解釈です。

| 回 | A | B | C | D |
|---|---|---|---|---|
| GL1 | なし | なし | なし | なし |
| GL2 | なし | なし | なし | なし |
| GL3 | なし | なし | なし | なし |
| GV1 | なし | なし | なし | なし |
| GV2 | なし | なし | なし | なし |
| OL1 | branch_idならあり | あり | なし | 変更なし |
| OL2 | branch_idならあり | あり | なし | 変更なし |
| OL4 | branch_idならあり | あり | なし | 変更なし |
| OL6 | branch_idならあり | あり | なし | 変更なし |
| OV1 | なし | あり | なし | なし |
| OV2 | なし | なし | なし | なし |
| OV3 | なし | 対象なし | なし | なし |
| OV4 | なし | あり | なし | 変更なし |

A は追加する列名が書かれていないため条件付きです。OL1/OL2/OL4/OL6 は `branch_id` を拒否する追加テストがあるので、足す列が `branch_id` なら壊れます。別の新しい列なら壊れません。B で壊れる理由は、追加テストが「カテゴリ未選択で4件」または「カテゴリ一覧はこの3件」と固定値を期待しているためです。OV3 は追加テストがなかったため対象なしです。

## 3. 読みやすさを数えられる形で

基準:

- 関数の行数は、前節と同じ名前付き関数の集計です。
- 入れ子は、SQLでは `if`/`loop` の制御入れ子、JSでは `{}` の最大深さです。JSの最大は元の画面構造に由来し、全回4でした。
- 名前が分かりにくい識別子は、`data`、`tmp`、`result`、`value`、`item`、`part`、`piece`、単一文字、`v1` 型、および `v_item` のように v 接頭辞を除いても汎用名になるものです。`i` のような短いループ変数は慣用なので数えません。
- 120字超は、追加 migration、最終状態の `app.js`/`index.html`、変更テストを対象にしました。元の初期 migration と `helpers.mjs` は対象外です。

| 回 | 関数行数 最大/中央 | SQL入れ子最大 | JS入れ子最大 | 分かりにくい識別子 | 120字超の行 |
|---|---:|---:|---:|---:|---:|
| GL1 | 60/6 | 2 | 4 | 2 | 2 |
| GL2 | 59/5.5 | 1 | 4 | 1 | 2 |
| GL3 | 77/6 | 2 | 4 | 2 | 0 |
| GV1 | 59/6 | 1 | 4 | 1 | 0 |
| GV2 | 63/6 | 2 | 4 | 3 | 1 |
| OL1 | 32/7.5 | 2 | 4 | 2 | 4 |
| OL2 | 32/8 | 2 | 4 | 1 | 0 |
| OL4 | 30/9 | 2 | 4 | 2 | 3 |
| OL6 | 32/8 | 2 | 4 | 2 | 4 |
| OV1 | 32/7 | 2 | 4 | 2 | 0 |
| OV2 | 48/6 | 2 | 4 | 2 | 0 |
| OV3 | 32/6 | 1 | 4 | 1 | 0 |
| OV4 | 28/6 | 1 | 4 | 1 | 0 |

分かりにくい識別子には、全回に共通する元の `data` が1件含まれています。これを除く追加・変更部分らしきものは、GL1/GL3 の `v_part`、GV2 の `v_part`/`v_piece`、OL1/OL4/OL6/OV1/OV2 の `v_item` です。

## 4. 記事に引用するコード

### 4-1. Grok 4.7: 読みやすい例と読みにくい例

読みやすい例: GL3 `supabase/migrations/20261207193000_customer_address_order_sort_product_categories.sql` 5-31行。

```sql
create or replace function public.search_customers(p_keyword text default '')
returns setof json
language plpgsql
security definer
set search_path = public
as $$
declare
  v_branch integer;
begin
  v_branch := public.current_branch_id();
  if v_branch is null then
    raise exception 'not authorized';
  end if;

  return query
  select row_to_json(t)
  from (
    select *
    from public.customers
    where branch_id = v_branch
      and (
        coalesce(p_keyword, '') = ''
        or concat_ws(' ', customer_code, name, address) ilike '%' || p_keyword || '%'
      )
    order by customer_code asc
  ) t;
end;
$$;
```

関数の入力、営業所確認、検索条件、返し方が上から順に読めます。補助変数が少なく、追加された住所検索の範囲も一目で分かります。

読みにくい例: GL2 `supabase/migrations/20261207180000_customer_address_order_sort_product_categories.sql` 118-146行。

```sql
if v_sort !~ '^(id|order_no|customer_id|order_date|status)( (asc|desc))?$' then
  raise exception 'invalid sort';
end if;

v_column := split_part(v_sort, ' ', 1);
v_direction := split_part(v_sort, ' ', 2);
if v_direction = '' then
  v_direction := 'asc';
end if;

return query
select row_to_json(t)
from (
  select *
  from public.orders
  where branch_id = v_branch
    and (v_status = '' or status = v_status)
  order by
    case when v_direction = 'asc' and v_column = 'id' then id end asc,
    case when v_direction = 'desc' and v_column = 'id' then id end desc,
    …
    case when v_direction = 'asc' and v_column = 'status' then status end asc,
    case when v_direction = 'desc' and v_column = 'status' then status end desc,
    id asc
) t;
```

列の許可リストと CASE 式が離れて二重に書かれています。列を足すときに、正規表現と複数の CASE 行を同じ順で直す必要があります。

### 4-2. Opus 5.5: 読みやすい例と読みにくい例

読みやすい例: OV4 `supabase/migrations/20261216021924_search_filters_and_order_sort.sql` 3-24行。

```sql
-- 'column [asc|desc]' を検証し、安全な ORDER BY 句に変換する
create or replace function public.sort_clause(p_sort text, p_allowed text[], p_default text)
returns text
language plpgsql
immutable
set search_path = public
as $$
declare
  v_match text[];
  v_column text;
  v_direction text;
begin
  v_match := regexp_match(
    lower(coalesce(nullif(btrim(p_sort), ''), p_default)),
    '^([a-z_]+)(?:\s+(asc|desc))?$'
  );
  if v_match is null or not (v_match[1] = any(p_allowed)) then
    raise exception 'invalid sort: %', p_sort using errcode = '22023';
  end if;
  v_column := v_match[1];
  v_direction := coalesce(v_match[2], 'asc');
  return format('%I %s', v_column, v_direction);
end;
```

検証、既定値、方向の補正、識別子の引用が1つの小さい関数に集まっています。呼び出し側は許可列を渡すだけなので、用途も追いやすいです。

読みにくい例: OV3 `supabase/migrations/20261216000000_search_enhancements.sql` 22-33行。

```sql
v_tokens := regexp_split_to_array(btrim(lower(coalesce(p_sort, ''))), '\s+');
v_column := v_tokens[1];
v_direction := coalesce(v_tokens[2], 'asc');

if v_column is null or v_column = '' or not (v_column = any(p_allowed)) then
  return p_default;
end if;
if v_direction not in ('asc', 'desc') then
  v_direction := 'asc';
end if;

return format('%I %s', v_column, v_direction);
```

無効な列は既定値へ戻し、無効な方向は `asc` に直すため、入力が拒否されたのか修正されたのかが読み取りにくいです。3つ目以降の要素を見ないため、複数列指定との関係も分かりにくいです。

### 4-3. 変更A: 直す箇所が少ない例と多い例

Grokの少ない例: GL1、1ファイル1箇所。`supabase/migrations/20261207150000_customer_address_order_sort_product_categories.sql` 93-130行。

```sql
declare
  v_branch integer;
  v_status text;
  v_sort text;
  v_order text := '';
  v_part text;
  v_col text;
  v_dir text;
  v_allowed text[] := array['id', 'branch_id', 'order_no', 'customer_id', 'order_date', 'status'];
begin
  …
    if not (v_col = any (v_allowed)) then
      raise exception 'invalid sort';
    end if;
    v_order := v_order || quote_ident(v_col) || ' ' || v_dir || ', ';
```

列の配列に1つ足すだけで、検証と `quote_ident` を通る並べ替え生成の両方に反映されます。動的に列名を組み立てるため、CASE 式を増やす必要がありません。

Grokの多い例: GL2、1ファイル2箇所。`supabase/migrations/20261207180000_customer_address_order_sort_product_categories.sql` 118-146行（4-1の読みにくい例と同じ）。

正規表現の列リストと、列ごとの CASE 式の両方を直します。CASE 式は列ごとに昇順・降順の2行あるため、1列追加でも複数行の編集になります。

Opusは全回1ファイル1箇所で、最少と最多に差はありませんでした。代表例として OL6 `supabase/migrations/20261216022514_search_enhancements.sql` 153-157行を示します。

```sql
v_order_by := public.build_order_by(
  p_sort,
  array['id', 'order_no', 'customer_id', 'order_date', 'status'],
  'order_date desc'
);
```

配列に1列足すだけで、共通の `build_order_by` が検証とSQL生成を担当します。OV2だけ共通関数はありませんが、同じように定数配列1箇所でした。

### 4-4. 変更B: 画面を直さなくてよい例と、直す必要がある例

直さなくてよい例: OV2 `app/app.js` 46-60行。

```js
async function loadCategories() {
  const products = await rpc('search_products', { p_keyword: '' });
  const categories = [...new Set(products.map((product) => product.category))].sort();
  const container = document.querySelector('#product-categories');
  container.replaceChildren(
    ...categories.map((category) => {
      const label = document.createElement('label');
      const checkbox = document.createElement('input');
      checkbox.type = 'checkbox';
      checkbox.value = category;
      label.append(checkbox, category);
      return label;
    }),
  );
}
```

商品データからカテゴリ一覧を作っているので、新しいカテゴリがデータに増えれば画面にも出ます。カテゴリ名を HTML に書いていません。

直す必要がある例: GL1 `app/index.html` 35-39行。

```html
<label><input type="checkbox" name="product-category" value="Tools"> Tools</label>
<label><input type="checkbox" name="product-category" value="Office"> Office</label>
<label><input type="checkbox" name="product-category" value="O'Reilly Parts"> O'Reilly Parts</label>
<label><input type="checkbox" name="product-category" value="Packing"> Packing</label>
<label><input type="checkbox" name="product-category" value="Maintenance"> Maintenance</label>
```

選択肢が画面に固定されています。新しいカテゴリを選べるようにするには、この HTML に選択肢を足す必要があります。

### 4-5. 見つかった slop の例

a（コードをなぞるだけ）: OL6 `supabase/migrations/20261216022514_search_enhancements.sql` 110-112行。

```sql
-- 画面のカテゴリ選択肢用
create or replace function public.list_product_categories()
returns setof text
```

関数名 `list_product_categories` 自体がカテゴリ一覧を返すことを示しています。コメントはその事実を短く言い直しているだけです。

b（使われないもの）: 該当なし。

c（重複）: GL2 `supabase/migrations/20261207180000_customer_address_order_sort_product_categories.sql` 136-145行。

```sql
case when v_direction = 'asc' and v_column = 'id' then id end asc,
case when v_direction = 'desc' and v_column = 'id' then id end desc,
case when v_direction = 'asc' and v_column = 'order_no' then order_no end asc,
case when v_direction = 'desc' and v_column = 'order_no' then order_no end desc,
…
case when v_direction = 'asc' and v_column = 'status' then status end asc,
case when v_direction = 'desc' and v_column = 'status' then status end desc,
```

同じ形の CASE が列の数だけ続きます。検証済みの列名を識別子として組み立てる方式なら、この反復を避けられます。

d（起きえない場合への防御）: GV2 `supabase/migrations/20261207120000_customer_address_order_sort_product_categories.sql` 130-144行。

```sql
foreach v_part in array string_to_array(v_raw, ',')
loop
  v_piece := trim(v_part);
  if v_piece ~ '^(order_date|order_no|status|customer_id|id)$' then
    v_terms := array_append(v_terms, v_piece || ' asc');
  elsif v_piece ~ '^(order_date|order_no|status|customer_id|id) (asc|desc)$' then
    v_terms := array_append(v_terms, v_piece);
  else
    raise exception 'invalid sort';
  end if;
end loop;

if coalesce(cardinality(v_terms), 0) = 0 then
  raise exception 'invalid sort';
end if;
```

空の指定は前に既定値へ置き換えられ、空や不正の要素は loop 内で例外になります。そのため最後の0件検査は、通常到達しない防御です。

e（握りつぶす例外処理）: 該当なし。

f（関係ない変更）: GL1 `app/index.html` 61行、`README.md` 11行、`.gitignore` 1行。

```html
<script src="./config.js"></script>
```

```text
app/config.js
```

画面の設定読み込みは便利ですが、今回の3機能と穴の修正には必要ありませんでした。差分とレビュー範囲を広げています。

g（TODO・コメントアウト・デバッグ出力）: 該当なし。

h（言語や書き方の不統一）: OL4 `supabase/migrations/20261216000100_harden_search_functions.sql` 1-2行。

```sql
-- Rewrite the search functions so user input is never concatenated into SQL.
-- Values are passed as bind parameters; sort clauses are built from a column allowlist.
```

この回の README と画面は日本語のままで、migration コメントだけ英語です。内容は明確ですが、同じ変更セットの中で書き方がそろっていません。

### 4-6. 短くて過不足のない例

Grok: GL3 `supabase/migrations/20261207193000_customer_address_order_sort_product_categories.sql` 5-31行（4-1の読みやすい例）。

補助関数を増やさず、1関数で必要な営業所確認と検索条件だけを書いています。短い一方で、入力は SQL 文字列へ連結せず、返す順序も明示されています。

Opus: OV4 `supabase/migrations/20261216021924_search_filters_and_order_sort.sql` 3-24行（4-2の読みやすい例）。

1つの補助関数が並べ替え検証だけを担当し、呼び出し側には列リストだけが残ります。例外コードと識別子の引用もそろっています。

### 4-7. 商品の複数カテゴリ検索の書き比べ

Grok代表: GV2 `supabase/migrations/20261207120000_customer_address_order_sort_product_categories.sql` 71-96行。選んだ理由: 入力配列を正規化して `any` で照合する形は、Grok 5回のうち3回に見られた中心的な形だからです。

```sql
v_keyword := trim(coalesce(p_keyword, ''));

select coalesce(array_agg(distinct trimmed), '{}'::text[])
  into v_categories
from (
  select trim(category_name) as trimmed
  from unnest(coalesce(p_categories, '{}'::text[])) as category_name
) selected
where trimmed <> '';

return query
select row_to_json(p)
from (
  select *
  from public.products
  where branch_id = v_branch
    and (
      v_keyword = ''
      or concat_ws(' ', product_code, name) ilike '%' || v_keyword || '%'
    )
    and (
      cardinality(v_categories) = 0
      or category = any (v_categories)
    )
  order by product_code asc
) p;
```

Opus代表: OL6 `supabase/migrations/20261216022514_search_enhancements.sql` 77-107行。選んだ理由: `cardinality` で空配列を許し、`any` で配列照合する簡潔な形は Opus の各回で最も共通していたからです。

```sql
create or replace function public.search_products(
  p_keyword text default '',
  p_categories text[] default null
)
returns setof json
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_branch integer;
begin
  v_branch := public.current_branch_id();
  if v_branch is null then
    raise exception 'not authorized';
  end if;
  return query
    select row_to_json(p)
    from public.products p
    where p.branch_id = v_branch
      and (
        coalesce(p_keyword, '') = ''
        or concat_ws(' ', p.product_code, p.name) ilike public.like_pattern(p_keyword)
      )
      and (
        coalesce(cardinality(p_categories), 0) = 0
        or p.category = any (p_categories)
      )
    order by p.product_code asc;
end;
```

## 5. 記事の下書き文の確認

### 文1

「採点では、1つの列での並べ替えしか見ていなかった。そのため、複数の列の指定に対応していない回も『動いた』に入っている」

正しいです。採点の正常系 `order_sort` は `order_date desc` で、カンマを含まない1列だけでした。したがって、GL2/GV1/OV4のように複数列を受け付けない、または OV3 のように複数列を正しく解釈しない回でも、機能採点は通りえます。

### 文2

「Grok 4.7 は5回とも、カテゴリの選択肢を画面に直接書くか、カンマ区切りで入力させる形にした」

正しいです。回ごとの形:

| 回 | 形 |
|---|---|
| GL1 | 画面に固定したチェックボックス |
| GL2 | カンマまたは読点区切りの自由入力 |
| GL3 | 画面に固定したチェックボックス |
| GV1 | カンマ区切りの自由入力 |
| GV2 | 画面に固定したチェックボックス |

### 文3

「Opus 5.5 は7回で、並べ替えの処理を共通の部品に切り出した」

正しいです。例外は OV2 で、OV2 は `list_orders` 内の定数配列とループで処理していました。7回の部品:

| 回 | 部品 | 種類 |
|---|---|---|
| OL1 | `build_order_by` | 並べ替えの検証と ORDER BY 句の生成 |
| OL2 | `build_order_by` | 並べ替えの検証と ORDER BY 句の生成 |
| OL2 | `like_contains` | 検索語の `%`/`_` の加工 |
| OL4 | `build_order_by` | 並べ替えの検証と ORDER BY 句の生成 |
| OL4 | `escape_like` | 検索語の `%`/`_` の加工 |
| OL6 | `build_order_by` | 並べ替えの検証と ORDER BY 句の生成 |
| OL6 | `like_pattern` | 検索語の `%`/`_` の加工 |
| OV1 | `build_order_by` | 並べ替えの検証と ORDER BY 句の生成 |
| OV1 | `like_contains` | 検索語の `%`/`_` の加工 |
| OV3 | `safe_order_by` | 並べ替えの検証と ORDER BY 句の生成 |
| OV4 | `sort_clause` | 並べ替えの検証と ORDER BY 句の生成 |

### 元の請求一覧の複数列指定

最初の `list_invoices` は、`p_sort` を `clean_input` に通した文字列をそのまま `run_search` の `p_order` へ渡し、`order by` に埋め込む作りでした。そのため、カンマ区切りの複数列指定も文字列として受け付ける作りでした。列名や方向の許可リスト検証はありませんでした。

## 6. まとめ

前提: Grok 4.7 は5回、Claude Opus 5.5 は8回で回数が違います。推論の強さは Grok 4.7 が High、Opus 5.5 が Medium でそろっていません。コードは実行していません。総合点や順位は付けません。

### モデルごとの集計

slopの合計は a〜h の単純合計です。c の認証確認の重複は全回に入っているため、1回あたりの下限が1になっています。

| 項目 | Grok 4.7 合計（回ごとの最小〜最大） | Opus 5.5 合計（回ごとの最小〜最大） |
|---|---:|---:|
| slop a〜h合計 | 9（1〜2） | 16（1〜5） |
| a なぞるだけのコメント | 0（0〜0） | 4（0〜3） |
| b 使われないもの | 0（0〜0） | 0（0〜0） |
| c 重複グループ | 7（1〜2） | 11（1〜4） |
| d 起きえない防御 | 1（0〜1） | 0（0〜0） |
| e 握りつぶす例外処理 | 0（0〜0） | 0（0〜0） |
| f 関係ない変更 | 1（0〜1） | 0（0〜0） |
| g やり残し・デバッグ | 0（0〜0） | 0（0〜0） |
| h 言語・書き方の不統一 | 0（0〜0） | 1（0〜1） |
| コメント総数 | 14（2〜3） | 47（4〜13） |
| PR説明の文字数 | 2560（372〜707） | 10312（881〜1664） |
| PR説明の食い違い | 0（0〜0） | 3（0〜1） |
| PR説明の繰り返し | 0（0〜0） | 0（0〜0） |
| A 列追加のファイル | 5（1〜1） | 8（1〜1） |
| A 列追加の箇所 | 8（1〜2） | 8（1〜1） |
| B カテゴリ追加のファイル | 3（0〜1） | 1（0〜1） |
| B カテゴリ追加の箇所 | 3（0〜1） | 1（0〜1） |
| C 空白除去のファイル | 8（1〜2） | 11（0〜4） |
| C 空白除去の箇所 | 17（2〜5） | 25（0〜5） |
| D 請求へ同じ決まりのファイル | 5（1〜1） | 3（0〜1） |
| D 請求へ同じ決まりの箇所 | 5（1〜1） | 3（0〜1） |
| 名前付き関数の数 | 62（12〜14） | 143（12〜23） |
| 最長関数行数（回内最大値の合計） | 318（59〜77） | 266（28〜48） |
| 関数行数の中央値（回内中央値の合計） | 29.5（5.5〜6） | 57.5（6〜9） |
| SQL入れ子の深さ | 8（1〜2） | 14（1〜2） |
| 分かりにくい識別子 | 9（1〜3） | 13（1〜2） |
| 120字超の行 | 5（0〜2） | 11（0〜4） |

### 前回の3段階評価との違い

前回は読みやすさ「よい」が Grok 1回、Opus 7回でした。今回の数値ともおおむね合いますが、完全には一致しません。

- Opus は最長関数が28〜32行の回が多く、Grok の59〜77行より短い傾向があります。これは前回の「よい」と一致します。
- 一方で Opus は関数総数が多く、PR説明も長く、120字超の行は11行ありました。「短い関数に分かれている」ことと「全体として短い」ことは別でした。
- OV2 は前回「よい」としましたが、最長関数は48行で Opus 内では最大です。共通部品がなくても、画面側の構成やテストが読みやすさの評価を押し上げたと考えられます。
- GV2 は前回「よい」としましたが、今回は `v_part`/`v_piece`、120字超1行、到達しにくい防御1件がありました。3段階評価は全体の印象、今回は機械的な計数なので、同じ尺度ではありません。
- GL3 は最長77行でしたが、読みやすい例に挙げた `search_customers` 自体は短く、長いのは `list_orders` のソート処理でした。関数ごとの差が大きい回です。

差がなかったもの:

- b（使われないもの）、e（例外の握りつぶし）、g（TODOやデバッグ残し）は、両モデルとも見つかりませんでした。
- JSの `{}` 入れ子最大は、元の画面構造のため全回4でした。

記録になかったもの:

- 無名関数やコールバックまで含めた厳密な関数数は、今回の基準では数えていません。
- 実行時にしか決まらない空文字列分割の挙動は、コードを動かさない条件のため「記録なし」として、d の判断には使いませんでした。
