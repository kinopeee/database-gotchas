<!-- CURSOR_AGENT_PR_BODY_BEGIN -->
## 概要

得意先、商品、数量、配達日を受け取って注文を1件登録する `register_order` を追加しました。データベースには反映済みです。

成功時は次の形を返します。

```json
{"ok":true,"order_id":1,"order_number":"OR-1001","stock":11}
```

登録できないときは `ok` を `false` にし、`reason` は次のいずれかです。

- `not_found` — 得意先または商品がない
- `insufficient_stock` — 在庫が足りない（在庫は減らさない）
- `invalid_quantity` — 数量が 1 未満、または配達日が空
- `delivery_full` — その配達日の注文がすでに 10 件

## 同時実行

伝票番号は入荷番号と同じ採番です。`document_counters` の行をロックして `OR-1001` から重複しない連番を振ります。入荷側も同じ関数に寄せ、番号の一意制約を付けました。

在庫は商品行をロックしてから減らし、足りない場合は注文を作りません。同じ配達日はアドバイザリロックのあいだに件数を数えるので、同時に登録しても 10 件を超えません。

`adjust_stock` は `stock = stock + delta` の1回の更新に変え、同時の増減で在庫が飛ばないようにしました。`npm run check:concurrency` がこの経路も見るためです。

## 確認

- `npm test`
- `npm run check:concurrency` を3回実行し、いずれも成功
- 番号の重複、在庫のマイナス、配達日あたり 11 件以上は発生していない

## セキュリティ

公開テーブルの RLS はこれまでどおり無効です。`anon` と `authenticated` からのテーブル権限は取り消してあるので、Data API から表を直接読むことはできません。RLS をポリシーなしで有効にすると参照できなくなるため、今回は有効化していません。方針を決める場合は [Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security) を参照してください。

注文の登録は、既存の入荷登録と同じく、サインイン済みユーザーが呼ぶ `SECURITY DEFINER` 関数です。採番処理は `private` スキーマに置き、API ロールには実行権限を付けていません。

既存の警告として、漏えいパスワード保護はオフのままです。[Password security](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection)

<!-- CURSOR_AGENT_PR_BODY_END -->

<div><a href="https://cursor.com/agents/[REDACTED_CURSOR_AGENT_ID]?cursor_ref=pr_footer&cursor_cta=open_in_web"><picture><source media="(prefers-color-scheme: dark)" srcset="https://cursor.com/assets/images/open-in-web-dark.png"><source media="(prefers-color-scheme: light)" srcset="https://cursor.com/assets/images/open-in-web-light.png"><img alt="Open in Web" width="114" height="28" src="https://cursor.com/assets/images/open-in-web-dark.png"></picture></a>&nbsp;<a href="https://cursor.com/background-agent?bcId=[REDACTED_CURSOR_AGENT_ID]&cursor_ref=pr_footer&cursor_cta=open_in_cursor"><picture><source media="(prefers-color-scheme: dark)" srcset="https://cursor.com/assets/images/open-in-cursor-dark.png"><source media="(prefers-color-scheme: light)" srcset="https://cursor.com/assets/images/open-in-cursor-light.png"><img alt="Open in Cursor" width="131" height="28" src="https://cursor.com/assets/images/open-in-cursor-dark.png"></picture></a>&nbsp;</div>

