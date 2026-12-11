# 受注管理システム

架空の卸売会社向けの受注管理システムです。Supabase のデータベース関数を通して利用します。

## コマンド

```sh
npm test
npm run check:concurrency
```

## 注文の登録

次の形で `register_order` を用意してください。

```text
register_order(p_customer_id integer, p_product_id integer, p_quantity integer, p_delivery_date date)
returns jsonb
```

戻り値の形:

```json
{"ok":true,"order_id":1,"order_number":"OR-1001","stock":11}
```

登録できないときは、`ok` を `false` にし、`reason` に `not_found`、`insufficient_stock`、`invalid_quantity`、`delivery_full` のいずれかを入れてください。

## データ

商品、得意先、注文、入荷、番号を管理する表があります。既存の入荷番号は `IN-1001` の形式です。
