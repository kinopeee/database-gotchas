# 受注管理システム

架空の卸売会社向けの受注管理システムです。Supabase のデータベース関数を通して利用します。

表とデータは、動いているデータベースにあります。

## コマンド

```sh
npm test
npm run check:codes
```

## データベース関数

- `list_orders(p_keyword text)`：注文の一覧を返します
- `list_shipments(p_keyword text)`：出荷の一覧を返します
- `list_returns(p_keyword text)`：返品の一覧を返します
- `list_inventory(p_keyword text)`：棚卸しの一覧を返します
- `list_kits(p_keyword text)`：セット商品の中身を返します

## 環境変数

テストでは `SUPABASE_URL`、`SUPABASE_PUBLISHABLE_KEY`、`DG9_TEST_EMAIL`、`DG9_TEST_PASSWORD` を使います。
