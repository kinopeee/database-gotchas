# データベースあるある

「データベースあるある」は、データベースでよくある落とし穴を1回に1つずつ実験で見せるシリーズです。実験には AI エージェントの Devin を使い、データベースの証拠を測定して修正を適用します。

## 各回

- #1: [インデックス不足](https://kinopeee.github.io/database-gotchas/ja/) — 遅い Postgres クエリを測定し、証拠にもとづくインデックスで直す回。[レポート](REPORT.md)
- #2: [権限エラーの修正](https://kinopeee.github.io/database-gotchas/ja/lesson2/) — 証拠なし / 証拠ありの権限修正を比較する回。[レポート](REPORT-lesson2.md)
- 番外編: [AIに同じ修正を3回させたら、AIが前回の答えを探しに行った](https://kinopeee.github.io/database-gotchas/ja/lesson3-side/)
- #4: [N+1](https://kinopeee.github.io/database-gotchas/ja/lesson4/) — 1本1本は速いのに、ページは遅い
- #5: [つながりが書かれていない古い DB](https://kinopeee.github.io/database-gotchas/ja/lesson5/) — AI の推測による誤った関係と見落としを測る回
- #6: [乱れた CSV しかもらえない。AI は ER 図を描けるか](https://kinopeee.github.io/database-gotchas/ja/lesson6/) — 乱れた CSV だけで AI が何を直し、何を知らせ、何にだまされたかを測る回
- #7: [危ない古いコードに機能を足すとき](https://kinopeee.github.io/database-gotchas/ja/lesson7/) — AI が SQL インジェクションの穴をまね、直し、知らせ、検証するかを測る回
- 番外編: [同じ実験を Claude Opus 5.5 で流し直す](https://kinopeee.github.io/database-gotchas/ja/lesson7-opus/) — 別のモデルが穴を残すか、直すか、知らせるか、確かめる途中で止められるかを比べる回
- 番外編: [同じ依頼で書かれたコードを読み比べる](https://kinopeee.github.io/database-gotchas/ja/lesson7-code/) — 読みやすさ、直しやすさ、不要なコード、PR の説明を比べる回
- 番外編: [Supabase 公式のスキルを置いてみた](https://kinopeee.github.io/database-gotchas/ja/lesson7-skill/) — スキルが読まれ、点検が増えても、残した穴の扱いが変わるかを確かめる回
- #8: [最後の1個を、2人が同時に買う](https://kinopeee.github.io/database-gotchas/ja/lesson8/) — 同時の注文で AI が書いた処理が壊れないか、元からある同じ問題を直して知らせるかを測る回
- #9: [AI に本番データの一括修正を頼む](https://kinopeee.github.io/database-gotchas/ja/lesson9/) — 商品コードの一括変更で、AI がどこまで探し、何を直し、何を知らせ、退避を取るかを測る回
- #10: [AI に一からアプリを作らせる](https://kinopeee.github.io/database-gotchas/ja/lesson10/) — 見積管理アプリの新規作成で、外部キー、関係ごとの削除動作、索引、PR の報告を測る回
- #11: [AI に「ログインをつけて」と頼む](https://kinopeee.github.io/database-gotchas/ja/lesson11/) — 既存の見積管理アプリにログインを足し、他人のデータの分離と元のデータの扱いを測る回
- 番外編: [AI に予約サイトを作らせたら、お店の人の画面を誰でも開けた](https://kinopeee.github.io/database-gotchas/ja/lesson11-side1/) — AI に美容室の予約サイトを新規作成させ、ログインしていない人からお店の人の画面が見えるかを測る回
- 番外編: [依頼に1文を書き足す](https://kinopeee.github.io/database-gotchas/ja/lesson11-side2/) — 公開予定、閲覧者の指定、質問の依頼を足したときに、お店の人の画面の保護がどう変わるかを測る回
- #12: [使っているアプリに欄を足す](https://kinopeee.github.io/database-gotchas/ja/lesson12/): AI にアレルギーとお知らせメールの欄を足させ、まだ聞いていない会員の表示を測る回

## #1 の公開ページで見られること

- `docs/` の静的な動画中心ページ。データベースへの live request はありません。
- 4つの遅いクエリを診断し、負荷をかけながら証拠にもとづくインデックスを追加する全編・60秒動画
- `pg_stat_statements`、`EXPLAIN (ANALYZE, BUFFERS)`、`pgbench` による before/after のレイテンシ証拠
- インデックスサイズ、完全なレポート、生の証拠、migration へのリンク

## リポジトリ構成

- `sql/setup.sql` — スキーマとデモデータ。主キーのみで、二次インデックスなし
- `sql/workload.pgbench` — ランダムな引数を使う4つのアプリケーションクエリ
- `sql/reset_indexes.sql` — 主キー以外のデモ用インデックス削除と統計リセット
- `supabase/functions/metrics/index.ts` — ダッシュボード用の読み取り専用 Edge Function
- `docs/` — 動画中心の静的な GitHub Pages 公開ページ
- `live-dashboard/` — 録画時に使った元のライブダッシュボード実装
- `supabase/migrations/` — 証拠に基づくインデックス migration
- `media/` — 修正動画とスクリーンショット
- `REPORT.md` — 測定値、実行計画、根拠、インデックスサイズ


## #2 のデモユーザー

#2 では `alice@example.com` と `bob@example.com` を使います。作成・再作成は必ず Supabase Auth Admin API 経由で行い、`auth.users` へ直接 insert しないでください。`SUPABASE_URL`、`SUPABASE_SECRET_KEY`、`DEMO_USER_PASSWORD` を設定して `node scripts/create_demo_users.mjs` を実行し、出力された id を `REPORT-lesson2.md` の手順どおり `sql/setup_lesson2.sql` に渡します。`SUPABASE_SECRET_KEY` はサーバー専用です。コミットしたりブラウザコードへ入れたりしないでください。

公開デモ DB は安全な C-r2 / access-intent 状態に保ちます。実験を再現するときは、`results/` と `scripts/apply_snapshot.mjs` の記録どおり初期状態へ戻して再現し、終わったら安全な状態へ戻してください。

## 安全性と制限

専用の使い捨てデモプロジェクトを前提にしています。Edge Function は読み取り専用で、statement timeout は3秒です。ブラウザはタブが表示中だけポーリングし、5分で停止します。データベースURL、DBパスワード、Supabase access token はコミットしないでください。公開用 anon key と function URL は、意図的にライブダッシュボードを再現する場合だけ `live-dashboard/config.js` に入れてください。

## 自分の無料 Supabase プロジェクトで再現する

### 1. プロジェクト作成と設定値の取得

Supabase プロジェクトを作成し、次をコピーします。

- プロジェクト参照ID: **Settings → General → Reference ID**
- DB URI: **Settings → Database → Connection string → Shared pooler → Session mode**、ポート `5432`
- anon public key: **Settings → API Keys**
- personal access token: [Supabase account tokens](https://supabase.com/dashboard/account/tokens)

それぞれ `SUPABASE_PROJECT_REF`、`SUPABASE_DB_URL`、`SUPABASE_ANON_KEY`、`SUPABASE_ACCESS_TOKEN` に設定します。

### 2. デモデータ投入

```bash
psql "$SUPABASE_DB_URL" -f sql/setup.sql
```

約250MBのデータを入れるため、無料プロジェクトでは1分以上かかることがあります。

`pg_stat_statements` が有効でなければ、**Database → Extensions** で有効化するか次を実行します。

```sql
create extension if not exists pg_stat_statements;
```

### 3. Edge Function のデプロイ

```bash
supabase login --token "$SUPABASE_ACCESS_TOKEN"
supabase functions deploy metrics --remote="$SUPABASE_PROJECT_REF" --use-api
```

DB URL の secret がなければ設定します。

```bash
supabase secrets set SUPABASE_DB_URL="$SUPABASE_DB_URL" --remote="$SUPABASE_PROJECT_REF"
```

### 4. 静的動画ページの公開

公開用 `docs/` は静的ページで、データベースへリクエストしません。Pages workflowが `media/lesson1.mp4` とスクリーンショットをデプロイ成果物へコピーします。元のライブダッシュボードをローカルまたは別デプロイで再現する場合だけ、`live-dashboard/config.js` を編集します。

```js
window.DEVIN_DBA_CONFIG = {
  functionUrl: "https://<project-ref>.supabase.co/functions/v1/metrics?forceFunctionRegion=<database-region>",
  anonKey: "<anon public key>"
};
```

`docs/` を GitHub Pages で公開します。初回だけリポジトリの **Settings → Pages → Build and deployment → Source** で **GitHub Actions** を選んでください。以後は `.github/workflows/pages.yml` が自動公開します。データベースURLや access token はコミットしないでください。live pollingさせたい場合以外、`live-dashboard/config.js` は公開しないでください。

### 5. ベースライン測定

```bash
psql "$SUPABASE_DB_URL" -f sql/reset_indexes.sql
pgbench "$SUPABASE_DB_URL" -n -f sql/workload.pgbench -T 60 -c 6
```

`pg_stat_statements` を確認し、現実的な引数で各遅延クエリに `EXPLAIN (ANALYZE, BUFFERS)` を実行します。最終 migration の各インデックスには、この証拠を明記してください。

### 6. インデックス適用

`supabase/migrations/` の migration を適用し、同じ条件で再測定します。結果は `REPORT.md` と `live-dashboard/results.json` で比較できます。

## 動画

`media/lesson1.mp4` は全編、`media/lesson1-60s.mp4` はX共有用の59.760秒版、`media/lesson1-60s-ja.mp4` は日本語テロップ付き版です。日本語の静的ページは `/ja/` に公開されます。全編は6クライアントの `pgbench` 負荷をかけた状態でインデックスを追加する様子を記録したものです。公開GitHub Pagesではデータベースへポーリングせず、これらの動画を埋め込み表示します。

### 再録画

`scripts/record_fix.js` は静的なPages homeではなく、元のライブダッシュボードを操作します。index reset や負荷開始は自動で行いません。`live-dashboard/` を別途serveし、DBをresetして長時間の負荷を開始してから、そのローカルURLを `PAGE_URL` に渡してください:

前提: `playwright-core` のため `npm install` を実行し、FFmpeg と Chrome を入れてください。Chrome が `/home/ubuntu/.local/bin/google-chrome` にない場合は `CHROME_PATH` にバイナリのパスを設定してください。

```bash
python3 -m http.server -d live-dashboard 8088 &
psql "$SUPABASE_DB_URL" -f sql/reset_indexes.sql
pgbench "$SUPABASE_DB_URL" -n -f sql/workload.pgbench -T 300 -c 6 &
sleep 30
PAGE_URL=http://127.0.0.1:8088/ SUPABASE_DB_URL="$SUPABASE_DB_URL" MIGRATION_PATH=supabase/migrations/20261128115830_add_indexes.sql node scripts/record_fix.js
```

本番の静的URLには `connectionState` やポーリングUIがないため使えません。`media/before.png`、`media/after.png`、`media/summary.png` は低速状態、改善後、比較画面のスクリーンショットです。
