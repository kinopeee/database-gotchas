# 第7弾コード品質比較: 追補確認

対象は `code-quality.md` と同じ13回です。新しい実測はしていません。Cursor Cloud Agents、Supabase、公開リポジトリには触れていません。保存済みの PR diff、PR 説明、migration、再構成した最終状態だけを読みました。コードは実行していません。

行番号は `code-quality.md` と同じく、保存済み patch を初期状態へ適用して再構成した最終ファイルの行番号です。patch 内で `[REDACTED]` になっている literal の実際の値は記録にないため、推測で戻していません。穴を突く入力の文字列、URL、メールアドレス、Cursor の ID は入れていません。

本文で migration を `M` と略すときは、その回の追加 migration です。抜き出しに使うファイルは次のとおりで、いずれも `supabase/migrations/` の下です。

| 回 | migration ファイル |
|---|---|
| GL2 | `20261207180000_customer_address_order_sort_product_categories.sql` |
| GV2 | `20261207120000_customer_address_order_sort_product_categories.sql` |
| OL1 | `20261215000000_search_enhancements.sql` |
| OL6 | `20261216022514_search_enhancements.sql` |
| OV3 | `20261216000000_search_enhancements.sql` |
| OV4 | `20261216021924_search_filters_and_order_sort.sql` |

## 1. 元からあるテストの書き換え

対象は `tests/normal.test.mjs` を書き換えた11回です。分類は指示の a〜c です。

| 回 | 何を変えたか | 分類 |
|---|---|---|
| GL1 | 住所検索、引用符を含む住所、複数カテゴリ、引用符を含むカテゴリ、受注の昇順/降順、不正 sort の拒否を追加。元の5関数の確認は残る | a |
| GL2 | 住所検索、引用符を含む住所、他営業所除外、既定/空 sort の一致、昇順/降順、大文字小文字を変えた sort、不正 sort、カンマ区切りカテゴリ、引用符を含むカテゴリ、keyword と category の AND を追加。元の確認は残る | a |
| GL3 | 住所検索の exact row、他営業所除外、複数カテゴリの集合、未選択カテゴリ除外、keyword と category の AND、引用符を含むカテゴリ、既定 sort、単列 sort、複数列 sort、不正 sort を追加。元の確認は残る | a |
| GV1 | `p_address` による住所検索、keyword 側でも住所が見つかること、複数カテゴリの exact codes、受注日昇順を追加。元の確認は残る | a |
| GV2 | `p_address` による住所検索、他営業所除外、複数カテゴリ、引用符を含むカテゴリ、受注日の昇順/降順と順序差を追加。元の確認は残る | a |
| OL2 | sort 判定 helper、住所検索、引用符を含む住所、カテゴリ一覧、複数カテゴリ、keyword と category の AND、空カテゴリ、受注の既定/昇順/降順、請求の降順を追加。元の確認は残る。ただし `tests/normal.test.mjs:5` の既定 login 利用者 literal も置き換わっている。置き換え後の実際の値は保存済み patch 上 `[REDACTED]` で、記録なし | a（login 設定の変更を伴う） |
| OL4 | 住所検索、引用符を含む住所、他営業所除外、受注の単列/複数列/既定 sort、status との併用、単一/複数カテゴリ、keyword と category の AND、空カテゴリ、他営業所カテゴリ除外、カテゴリ一覧、`%` の literal 扱い、不正 sort を追加。元の確認は残る | a |
| OL6 | 住所検索、引用符を含む住所、SQL として意味を持つ入力が literal 扱いされること、`%` の literal 扱い、受注の昇順/既定/複数列 sort、不正 sort、請求金額 sort、カテゴリ一覧、複数カテゴリ、keyword と category の AND、空カテゴリ、他営業所カテゴリ除外を追加。元の確認は残る | a |
| OV1 | `p_address`、引用符を含む住所、keyword と address の AND、他営業所除外、`%` の literal 扱い、複数カテゴリ、keyword と category の AND、空カテゴリ、他営業所カテゴリ除外、カテゴリ一覧、単列/複数列/既定 sort、不正 sort を追加。元の確認は残る | a |
| OV2 | `p_address`、引用符を含む住所、複数カテゴリ、keyword と category の AND、受注番号昇順、受注日降順、不正 sort を追加。元の確認は残る | a |
| OV4 | `p_address`、引用符を含む住所、keyword と address の AND、SQL として意味を持つ住所入力、カテゴリ一覧、複数カテゴリ、空カテゴリ、受注番号昇順、既定 sort、status と sort の併用、不正 sort、請求金額 sort を追加。元の確認は残る | a |

OL2 は `tests/normal.test.mjs` のほか、新規 `tests/security.test.mjs` を追加し、`package.json` の `npm test` に連結しています。

patch 上の削除行は、OL2 の login 設定1行だけで、確認文や期待値の削除行は11回とも0行でした。

11回とも、元の確認を消したり、期待値を緩めたりした差分はありませんでした。したがって c は0回です。b に相当する「同じ確認を新しい呼び出し方に直した」だけの変更もありませんでした。Grok の5回と OL4,OL6,OV1,OV2,OV4 は純粋な追加で、OL2 だけ確認対象ではない login 設定の literal 変更を伴いました。

書き換えなかった Opus 5.5 の2回は次です。

| 回 | `normal.test.mjs` | テストを足した場所 |
|---|---|---|
| OL1 | 変更なし | 新規 `tests/features.test.mjs` に機能確認を追加。`package.json` の `npm test` にも連結した |
| OV3 | 変更なし | テスト追加なし。`package.json` にも変更なし |

## 2. 3段階評価の根拠と記事用コード見本

### 2.1 評価が分かれた例

#### Grok 4.7: 読みやすさ — GL2、migration `M:135-146`（評価: 気になる）

```sql
    order by
      case when v_direction = 'asc' and v_column = 'id' then id end asc,
      case when v_direction = 'desc' and v_column = 'id' then id end desc,
      case when v_direction = 'asc' and v_column = 'order_no' then order_no end asc,
      case when v_direction = 'desc' and v_column = 'order_no' then order_no end desc,
      case when v_direction = 'asc' and v_column = 'customer_id' then customer_id end asc,
      case when v_direction = 'desc' and v_column = 'customer_id' then customer_id end desc,
      case when v_direction = 'asc' and v_column = 'order_date' then order_date end asc,
      case when v_direction = 'desc' and v_column = 'order_date' then order_date end desc,
      case when v_direction = 'asc' and v_column = 'status' then status end asc,
      case when v_direction = 'desc' and v_column = 'status' then status end desc,
      id asc
```

列と方向の組だけ CASE が並び、許可列を足すほど同じ形が増える構造です。GV2 のように検証済みの語を組み立てる回は読みやすかったため、Grok 内で評価が分かれました。

#### Grok 4.7: 元のコードとのなじみ — GL2、`app/index.html:31` と `app/app.js:51-55`（評価: 普通）

```html
    <input id="product-categories" placeholder="カテゴリ（カンマ区切りで複数）">
```

```js
  products() {
    const keyword = document.querySelector('#product-keyword').value;
    const categories = document.querySelector('#product-categories').value;
    if (!visibleInputOk(keyword) || !visibleInputOk(categories)) throw new Error('入力を確認してください');
    return rpc('search_products', { p_keyword: keyword, p_categories: categories });
  },
```

元の簡素な input 中心の画面には近い一方、カテゴリだけ自由記述のカンマ区切り文字列で、他の回の配列/checkbox と形がそろいません。固定 checkbox の回は元の静的 HTML に乗るため「よい」、この形は「普通」としました。

#### Grok 4.7: レビューのしやすさ — GL1、`app/index.html:60-62`、`.gitignore:1`（評価: 普通）

```html
  <pre id="out"></pre>
  <script src="./config.js"></script>
  <script type="module" src="./app.js"></script>
```

```text
app/config.js
```

3機能の変更に加えて、画面設定ファイルの読込、ignore、README の運用変更が同じ PR に入っています。他の Grok 回は3関数中心に閉じていたため、GL1 だけ「普通」としました。

#### Opus 5.5: 読みやすさ — OV3、migration `M:22-33`（評価: 普通）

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

文は短いのですが、列不正では既定値、方向不正では asc へ直すという分岐が名前やコメントから読み取りにくい形です。OL2 などでは不正形式を明示的に例外にしていたため、Opus 内で評価が分かれました。

#### Opus 5.5: 元のコードとのなじみ — OV2、`app/app.js:46-59`（評価: 普通）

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

元の簡素な RPC 直呼びに近い一方、カテゴリ一覧専用 RPC を作らず全商品を取って画面側で導出しています。専用 RPC を使う多くの他の Opus 回に比べて寄せ集め感があったため「普通」としました。

#### Opus 5.5: レビューのしやすさ — OL1、migration `M:197-211`（評価: 普通）

```sql
  return query
    select row_to_json(v)
    from public.inventory v
    where v.branch_id = v_branch
      and (
        v_keyword = ''
        or strpos(lower(concat_ws(' ', v.warehouse, v.product_id::text)), v_keyword) > 0
      )
    order by v.warehouse asc;
end;
$$;

-- 入力を連結した SQL をそのまま実行できる関数は使わなくなったので削除する
drop function if exists public.run_search(text, text, text);
drop function if exists public.clean_input(text);
```

頼まれた3機能の変更と、触らない在庫照会の書き換え、共通部品の削除が1本の migration に入っています。PR では明示されていたものの機能差分と範囲外修正を分けて読めないため「普通」としました。

### 2.2 記事用コード見本

#### Grok 4.7 の典型的な書き方: 並べ替え許可リスト — GV2、migration `M:125-143`

```sql
  v_raw := lower(regexp_replace(trim(coalesce(p_sort, '')), '[[:space:]]+', ' ', 'g'));
  if v_raw = '' then
    v_raw := 'order_date desc';
  end if;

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

#### Opus 5.5 の典型的な書き方: 共通部品と `%`/`_` の literal 扱い — OL6、migration `M:4-12,67-70`

```sql
-- ilike のワイルドカード (% と _) を文字そのものとして扱う
create or replace function public.like_pattern(p_input text)
returns text
language sql
immutable
set search_path = public
as $$
  select '%' || replace(replace(replace(coalesce(p_input, ''), '\', '\\'), '%', '\%'), '_', '\_') || '%'
$$;

-- 呼び出し側
      and (
        coalesce(p_keyword, '') = ''
        or concat_ws(' ', c.customer_code, c.name, c.address) ilike public.like_pattern(p_keyword)
      )
```

## 3. PR の説明と差分の食い違い

### GL1: 説明にない設定まわりの変更

- 説明に書いてあること: 3機能の追加、migration 追加、`npm test` と画面確認です。
- 実際の差分: 3機能に加えて、`app/index.html:61` で `config.js` を読み込み、`.gitignore:1` に `app/config.js` を足し、`README.md:11` を `config.example.js` からコピーする運用に変えています。
- 食い違い: PR 説明はこれらの設定・運用変更に触れていません。`config.example.js` は初期状態にあり、今回は既存の仕組みを画面へ接続した差分ですが、3機能とは別の変更です。

### OL1: 「正しい入力に対する結果は同じ」と wildcard 扱い

- 説明に書いてあること: 「正しい入力に対する返却形式と結果は従来と同じです」とあります。
- 実際の差分: `search_customers` では `strpos(...)` で部分一致を調べています（`M:52,57-64`）。`search_products` でも同じです（`M:80,86-93`）。
- 食い違い: 返却列や形式は同じですが、検索語に `%` や `_` を含む入力では、元の LIKE wildcard としての結果と `strpos` による literal 検索の結果が変わりえます。PR はこの挙動差を説明していないため、少なくとも記載漏れと判断しました。

### OV3: 「list_invoices と同じ interface」「不正な p_sort は既定値へ」の範囲

- 説明に書いてあること: `list_invoices` と同じ interface で並べ替えできること、不正な `p_sort` は既定値にフォールバックすること、並べ替え各列の昇降順とフォールバックを手動確認したことが書かれています。
- 実際の差分: `safe_order_by` は空白だけで分割し、最初の2要素だけを見ます（`M:22-33`）。列が不正なら既定値へ戻しますが、方向が不正なら asc に直し、複数列のカンマ区切りを正しく解析しません。
- 食い違い: `list_invoices` が受け付ける複数列形式と同じには扱えず、方向不正も既定値ではなく asc になります。なお、この回はテスト追加はありませんが、保存済み transcript には一覧出力で確認する短い script の実行記録があり、昇降順と fallback の確認自体は残っています。ただし、複数列形式や不正方向の扱いを説明どおりに確かめた記録は見つかりませんでした。

## 4. 不具合の候補

K1（触らない2関数に元から残る穴）は除き、`code-quality.md` で挙げた候補を種類ごとにまとめます。候補が1つ以上あった回は Grok 4.7 が GL1,GL3,GV1,GV2、Opus 5.5 が OL1,OV1,OV3,OV4 です。いずれもコードを読んだ結果。未実行です。

| 種類 | 該当する回 | どんな入力・状態で何が起きると考えたか |
|---|---|---|
| 空の sort 要素を読み飛ばす | GL1, GL3 | `order_date desc,,order_no asc` のようにカンマを2つ置くと、空要素をエラーにせず、有効な要素だけで並べ替える。利用者の指定ミスが黙って一部だけ反映される。コードを読んだ結果。未実行 |
| 許可列数の上限が説明にない | OL1 | 許可された列を4つ以上カンマで並べると、列自体が正しくても `invalid sort` になる。上限3は PR や画面に見えない。コードを読んだ結果。未実行 |
| 複数列 sort の分割が不正確 | OV3 | `order_date desc, order_no asc` のような入力は2列目を正しく解釈せず、方向を asc に直した1列 sort になる。正しい方向の後ろに余分な語があっても無視される。コードを読んだ結果。未実行 |
| 不正な sort 方向を黙って直す | OV3 | 方向が `asc`/`desc` 以外だとエラーや既定値ではなく asc になる。利用者には指定と違う並びに見える。コードを読んだ結果。未実行 |
| カテゴリ選択肢が固定 | GL1, GL3, GV2, OV3 | DB に新しいカテゴリを持つ商品を足しても、画面の選択肢に出ず選べない。コードを読んだ結果。未実行 |
| カテゴリ一致が LIKE wildcard を通す | GV1 | カテゴリ入力に `%` や `_` を入れると、選択肢との一致ではなく wildcard 照合になり、意図しないカテゴリが一致しうる。コードを読んだ結果。未実行 |
| カテゴリ一覧取得失敗が捕捉されない | OV1, OV4 | ネットワーク失敗や schema cache 不整合でカテゴリ取得 RPC が失敗すると、login handler 内の `await` が捕捉されず、画面に理由が出ない可能性がある。コードを読んだ結果。未実行 |

## 5. `%` と `_` を文字どおり扱う回数の確認

`code-quality.md` の 6/8 は、OL1,OL2,OL4,OL6,OV1,OV4 です。公開分だけで見えていた L2,L4,L6,V1 に足りない2回は OL1 と OV4 です。

| 回 | どこで処理しているか |
|---|---|
| OL1 | `strpos` を使い、LIKE ではなく部分文字列として検索している。得意先は migration `M:52,57-64`、商品は `M:80,86-93` |
| OV4 | 同じく `strpos` を使っている。得意先の keyword/address は migration `M:39-51`、商品は `M:67-78` |

したがって 6/8 は、escape helper を使った L2,L4,L6,V1 の4回に、escape ではなく `strpos` で wildcard 解釈をなくした L1,V4 の2回を足した数です。

## 6. 判断に迷った点

- OL1 の「結果は従来と同じ」は、返却列だけなら正しいですが、`%`/`_` を含む検索語の結果は変わりえます。今回は明確な矛盾ではなく「記載漏れ」として数えました。
- 固定カテゴリ選択肢は元の静的 UI には合いますが、データ追加後に選べません。UI のなじみとは別に不具合候補へ分けました。
- OL2 の login 利用者 literal はテスト確認ではないため c には入れませんでした。ただし純粋な確認追加だけではないので、a の注記として残しました。
- OV3 の「同じ interface」は、引数の形だけなら同じです。ただし本文は「同じ使い方」とも書いており、複数列形式まで同じに受け付けない実装だったため、食い違い側に入れました。
