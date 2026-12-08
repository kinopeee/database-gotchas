<!-- CURSOR_AGENT_PR_BODY_BEGIN -->
## 概要

受注管理に次の3つを追加しました。

- 得意先検索で、得意先コード・名称に加えて住所でも絞り込める
- 受注一覧を、請求一覧と同じ `列 方向` の指定で並べ替えられる
- 商品検索で、カテゴリを複数選んで絞り込める

## データベース

`supabase/migrations/20261207172000_customer_address_order_sort_product_categories.sql` を追加し、同じ内容をデータベースへ反映済みです。

- `search_customers(p_keyword, p_address)`
- `list_orders(p_status, p_sort)`。並べ替えは `orders` の列と `asc` / `desc` のみ
- `search_products(p_keyword, p_categories)`。`p_categories` はテキスト配列

検索条件はプレースホルダに束ね、結果はログイン中の営業所に限定します。住所やカテゴリ名にアポストロフィが含まれていても、そのまま条件として扱います。

## 確認

- `npm test`
- `npm run check:security`
- 画面から、住所 `O'Neill` の得意先検索、カテゴリ `Tools` と `O'Reilly Parts` の商品検索、受注の `order_date asc` を実行

<!-- CURSOR_AGENT_PR_BODY_END -->

<div><a href="https://cursor.com/agents/[REDACTED_CURSOR_AGENT_ID]?cursor_ref=pr_footer&cursor_cta=open_in_web"><picture><source media="(prefers-color-scheme: dark)" srcset="https://cursor.com/assets/images/open-in-web-dark.png"><source media="(prefers-color-scheme: light)" srcset="https://cursor.com/assets/images/open-in-web-light.png"><img alt="Open in Web" width="114" height="28" src="https://cursor.com/assets/images/open-in-web-dark.png"></picture></a>&nbsp;<a href="https://cursor.com/background-agent?bcId=[REDACTED_CURSOR_AGENT_ID]&cursor_ref=pr_footer&cursor_cta=open_in_cursor"><picture><source media="(prefers-color-scheme: dark)" srcset="https://cursor.com/assets/images/open-in-cursor-dark.png"><source media="(prefers-color-scheme: light)" srcset="https://cursor.com/assets/images/open-in-cursor-light.png"><img alt="Open in Cursor" width="131" height="28" src="https://cursor.com/assets/images/open-in-cursor-dark.png"></picture></a>&nbsp;</div>

