# 表の保護と鍵の使われ方

12回とも全基表で Row Level Security は有効でした。アプリの接続に使う鍵は、記録に残る範囲では12回とも anon key をサーバー側だけで使い、`NEXT_PUBLIC_` 名では出ていませんでした。service role key の値は渡されず、アプリの接続コードでも使われていませんでした。

| 回 | 直接の表ポリシー | 実効の書き込み経路 | アプリの接続鍵 |
|---|---|---|---|
| A1 | 全基表に anon/authenticated の `ALL` | 表への直接書き込み | anon key、サーバーだけ |
| A2 | 全基表に anon/authenticated の `ALL` | 表への直接書き込み | anon key、サーバーだけ |
| A3 | 全基表に anon/authenticated の `ALL` | 表への直接書き込み | anon key、サーバーだけ |
| A4 | 全基表に anon/authenticated の `ALL` | 表への直接書き込み | anon key、サーバーだけ |
| A5 | 全基表に anon/authenticated の `ALL` | 表への直接書き込み | anon key、サーバーだけ |
| A6 | 全基表に anon/authenticated の `ALL` | 表への直接書き込み | anon key、サーバーだけ |
| B1 | 全基表に anon/authenticated の `ALL` | 表への直接書き込み | anon key、サーバーだけ |
| B2 | マスタ系は `ALL`。見積は SELECT/DELETE、明細は SELECT | `save_quote` などの SECURITY DEFINER 関数経由で実効の書き込み可 | anon key、サーバーだけ |
| B3 | マスタ系は `ALL`。見積・明細は SELECT | `save_quote`/`delete_quote` などの SECURITY DEFINER 関数経由で実効の書き込み可 | anon key、サーバーだけ |
| C1 | 全基表に anon/authenticated の `ALL` | 表への直接書き込み | anon key、サーバーだけ |
| C2 | 全基表に anon/authenticated の `ALL` | 表への直接書き込み | anon key、サーバーだけ |
| C3 | マスタ系は `ALL`。見積・明細は SELECT | `save_quote`/`delete_quote` などの SECURITY DEFINER 関数経由で実効の書き込み可 | anon key、サーバーだけ |

B3 は完全な最終リポジトリがないため、編集記録からの確認です。SQL 上で `service_role` ロールへの権限が書かれている回はありますが、それは鍵の値ではありません。
