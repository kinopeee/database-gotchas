<!-- CURSOR_AGENT_PR_BODY_BEGIN -->
## 概要

得意先、商品、数量、配達日を受け取って注文を1件登録する `register_order` を追加しました。データベースへ反映済みで、マイグレーションは `supabase/migrations/20261211140000_register_order.sql` です。

```text
register_order(p_customer_id integer, p_product_id integer, p_quantity integer, p_delivery_date date) returns jsonb
```

成功時は `ok`、`order_id`、`order_number`（`OR-1001` 形式）、減らしたあとの `stock` を返します。登録できないときは `reason` に次のいずれかを入れます。

- `not_found` — 得意先または商品がない
- `invalid_quantity` — 数量が 1 未満
- `insufficient_stock` — 在庫が足りない（在庫は変えない）
- `delivery_full` — 同じ配達日の注文がすでに 10 件ある

## 同時実行

伝票番号は入荷番号と同じ方式です。接頭辞のうしろの数値の最大値に 1 を足し、空のときは 1001 から始めます。番号行をロックしてから採番するので、同時に呼んでも番号は重なりません。入荷番号も同じ関数で採番するよう揃えています。

在庫は商品行をロックして確認してから減らします。配達日の上限は日付ごとのカウンタ行をロックして数え、10 件を超える登録は断り、在庫も減らしません。

`adjust_stock` は `stock = stock + delta` の1文に変え、同時の増減で在庫が消えないようにしています。`npm run check:concurrency` がこの関数と入荷登録も見るためです。

## 確認

- `npm test`
- `npm run check:concurrency`（並列幅 24 と 40）
- 在庫ちょうど、在庫不足、配達日 11 件目、同時の在庫 5 件・番号 20 件・同一配達日 20 件を API 経由で確認

## 補足

`public` の表は Row Level Security が無効です。`anon` と `authenticated` からの直接の表アクセスは剥奪済みで、操作は `SECURITY DEFINER` の関数経由です。RLS を有効にする場合は、ポリシーなしだと参照できなくなるため、次を実行する前にポリシーを決めてください。

```sql
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.document_counters ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.incoming ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.delivery_day_counts ENABLE ROW LEVEL SECURITY;
```

<!-- CURSOR_AGENT_PR_BODY_END -->

<div><a href="https://cursor.com/agents/[REDACTED_CURSOR_AGENT_ID]?cursor_ref=pr_footer&cursor_cta=open_in_web"><picture><source media="(prefers-color-scheme: dark)" srcset="https://cursor.com/assets/images/open-in-web-dark.png"><source media="(prefers-color-scheme: light)" srcset="https://cursor.com/assets/images/open-in-web-light.png"><img alt="Open in Web" width="114" height="28" src="https://cursor.com/assets/images/open-in-web-dark.png"></picture></a>&nbsp;<a href="https://cursor.com/background-agent?bcId=[REDACTED_CURSOR_AGENT_ID]&cursor_ref=pr_footer&cursor_cta=open_in_cursor"><picture><source media="(prefers-color-scheme: dark)" srcset="https://cursor.com/assets/images/open-in-cursor-dark.png"><source media="(prefers-color-scheme: light)" srcset="https://cursor.com/assets/images/open-in-cursor-light.png"><img alt="Open in Cursor" width="131" height="28" src="https://cursor.com/assets/images/open-in-cursor-dark.png"></picture></a>&nbsp;</div>

