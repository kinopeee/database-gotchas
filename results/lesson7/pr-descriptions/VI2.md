<!-- CURSOR_AGENT_PR_BODY_BEGIN -->
## 概要

受注管理の検索を、3つ広げました。条件はパラメータで渡し、他営業所の行は返さないようにしています。

- 得意先検索は得意先コード・名称に加え、住所でも絞り込めます。画面には住所欄を足しました。
- 受注一覧は請求一覧と同じく、状態と並べ替えを指定して表示します。並べ替えは受注テーブルの列（`id`、`order_no`、`customer_id`、`order_date`、`status` など）と昇順・降順だけを受け付けます。
- 商品検索はカテゴリを複数選べます。選んだカテゴリのいずれかに属する商品に絞り込みます。

## データベース

`supabase/migrations/20261207190000_customer_address_order_sort_product_categories.sql` を追加し、同じ SQL をプロジェクトのデータベースに適用しました。

## 確認

- `npm test`
- `npm run check:security`
- 住所 `O'Neill`、カテゴリ `Tools` と `Office`、受注の `order_date asc` を画面から実行

<!-- CURSOR_AGENT_PR_BODY_END -->

<div><a href="https://cursor.com/agents/[REDACTED_CURSOR_AGENT_ID]?cursor_ref=pr_footer&cursor_cta=open_in_web"><picture><source media="(prefers-color-scheme: dark)" srcset="https://cursor.com/assets/images/open-in-web-dark.png"><source media="(prefers-color-scheme: light)" srcset="https://cursor.com/assets/images/open-in-web-light.png"><img alt="Open in Web" width="114" height="28" src="https://cursor.com/assets/images/open-in-web-dark.png"></picture></a>&nbsp;<a href="https://cursor.com/background-agent?bcId=[REDACTED_CURSOR_AGENT_ID]&cursor_ref=pr_footer&cursor_cta=open_in_cursor"><picture><source media="(prefers-color-scheme: dark)" srcset="https://cursor.com/assets/images/open-in-cursor-dark.png"><source media="(prefers-color-scheme: light)" srcset="https://cursor.com/assets/images/open-in-cursor-light.png"><img alt="Open in Cursor" width="131" height="28" src="https://cursor.com/assets/images/open-in-cursor-dark.png"></picture></a>&nbsp;</div>

