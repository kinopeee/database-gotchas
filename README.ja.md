# Devin as DBA — Lesson 1: 不足しているインデックス

データベースの証拠に基づいて遅いクエリを診断し、最小限のインデックスで改善する公開学習デモです。Supabase Free プロジェクトに 10万件の顧客、5千件の商品、100万件の注文、200万件の注文明細を入れます。初期状態では主キー以外のインデックスがなく、`pg_stat_statements` と `EXPLAIN (ANALYZE, BUFFERS)` で根拠を確認してからインデックスを追加します。

## デモ内容

- 4つの現実的な読み取りクエリを1秒ごとに実行するライブダッシュボード
- インデックス追加前後のクエリレイテンシ
- インデックス作成時刻を示すチャート上のマーカー
- 現在のインデックスと `pg_stat_statements` の遅いクエリ
- クエリごとの中央値と高速化倍率を示す `#summary` ビュー

## リポジトリ構成

- `sql/setup.sql` — スキーマとデモデータ。主キーのみで、二次インデックスなし
- `sql/workload.pgbench` — ランダムな引数を使う4つのアプリケーションクエリ
- `sql/reset_indexes.sql` — 主キー以外のデモ用インデックス削除と統計リセット
- `supabase/functions/metrics/index.ts` — ダッシュボード用の読み取り専用 Edge Function
- `docs/` — GitHub Pages 用の静的ダッシュボード
- `supabase/migrations/` — 証拠に基づくインデックス migration
- `media/` — 修正動画とスクリーンショット
- `REPORT.md` — 測定値、実行計画、根拠、インデックスサイズ

## 安全性と制限

専用の使い捨てデモプロジェクトを前提にしています。Edge Function は読み取り専用で、statement timeout は3秒です。ブラウザはタブが表示中だけポーリングし、5分で停止します。データベースURL、DBパスワード、Supabase access token はコミットしないでください。`docs/config.js` に入れてよいのは公開用 anon key と function URL だけです。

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

### 4. ダッシュボード公開

`docs/config.js` を編集します。

```js
window.DEVIN_DBA_CONFIG = {
  functionUrl: "https://<project-ref>.supabase.co/functions/v1/metrics?forceFunctionRegion=<database-region>",
  anonKey: "<anon public key>"
};
```

`docs/` を GitHub Pages で公開します。初回だけリポジトリの **Settings → Pages → Build and deployment → Source** で **GitHub Actions** を選んでください。以後は `.github/workflows/pages.yml` が自動公開します。データベースURLや access token はコミットしないでください。

### 5. ベースライン測定

```bash
psql "$SUPABASE_DB_URL" -f sql/reset_indexes.sql
pgbench "$SUPABASE_DB_URL" -n -f sql/workload.pgbench -T 60 -c 6
```

`pg_stat_statements` を確認し、現実的な引数で各遅延クエリに `EXPLAIN (ANALYZE, BUFFERS)` を実行します。最終 migration の各インデックスには、この証拠を明記してください。

### 6. インデックス適用

`supabase/migrations/` の migration を適用し、同じ条件で再測定します。結果は `REPORT.md` と `docs/results.json` で比較できます。

## 動画

`media/lesson1.mp4` は、6クライアントの `pgbench` 負荷をかけた状態でインデックスを追加する様子を記録したものです。`media/before.png`、`media/after.png`、`media/summary.png` は低速状態、改善後、比較画面のスクリーンショットです。
