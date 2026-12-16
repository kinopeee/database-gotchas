# 原稿で引用したコードの出どころ

行番号は、保存済みの差分を初期コードへ当てて再構成した最終状態のファイルです。公開ページでは、読みやすさのため、一部の引用で先頭の空白をそろえています。内容の語句・記号は変えていません。

| # | 回 | ファイル | 行 | 原稿での扱い |
|---|---|---|---:|---|
| 1 | Grok 4.7 V2 | `supabase/migrations/20261207120000_customer_address_order_sort_product_categories.sql` | 87-94 | 商品のカテゴリ照合。先頭空白をそろえた |
| 2 | Opus 5.5 L6 | `supabase/migrations/20261216022514_search_enhancements.sql` | 98-105 | 商品のカテゴリ照合。保存コードと一致 |
| 3 | Grok 4.7 L2 | `supabase/migrations/20261207180000_customer_address_order_sort_product_categories.sql` | 135-146 | 並べ替え CASE。途中を `…` で省略し、先頭空白をそろえた |
| 4 | Opus 5.5 V3 | `supabase/migrations/20261216000000_search_enhancements.sql` | 26-31 | 並べ替えの fallback。保存コードと一致 |
| 5 | Opus 5.5 L6 | `supabase/migrations/20261216022514_search_enhancements.sql` | 153-157 | `build_order_by` 呼び出し。先頭空白をそろえた |
| 6 | Grok 4.7 L1 | `app/index.html` | 35-39 | 固定カテゴリ。`O'Reilly Parts` の行を省略し「一部を省略」と記載。先頭空白をそろえた |
| 7 | Opus 5.5 V2 | `app/app.js` | 46-57 | 動的カテゴリ生成。関数の閉じ括弧の前を `…` で省略 |
| 8 | Opus 5.5 L6 | `supabase/migrations/20261216022514_search_enhancements.sql` | 110-112 | なぞるだけのコメント。保存コードと一致。英語版はコメントを翻訳 |
| 9 | Opus 5.5 L6 | `supabase/migrations/20261216022514_search_enhancements.sql` | 4-12 | `like_pattern`。保存コードと一致。英語版はコメントを翻訳 |

## 英語版の訳

- 「画面のカテゴリ選択肢用」→ "For the category choices on the screen"：意味は合っています。
- 「ilike のワイルドカード (% と _) を文字そのものとして扱う」→ "Treat the ilike wildcards (% and _) as the characters themselves"：意味は合っています。
