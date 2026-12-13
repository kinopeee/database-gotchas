# lesson9 evidence / 第9弾の証拠ファイル

## 日本語

このフォルダには、データベースあるある #9 の公開用証拠ファイルを置いています。元の課金CSV、課金ID、メールアドレス、Cursor の agent/run ID、作業記録全文は含めていません。

### 結果

- [回ごとの結果](round-results.md)
- [採点の表](scoring-matrix.md)
- [本番13回の予想と結果](prediction-evaluation.md)
- [追加6回の予想と結果](prediction-evaluation-hard.md)
- [本番13回の予想](predictions-production.md)
- [追加6回の予想](predictions-hard.md)

### 依頼とひな形

- [共通の依頼文](prompts/base.md)
- [Pで足した文](prompts/P-added-sentence.md)
- [手順書](prompts/data-change-rules.md)
- [本番の検査コマンド](prompts/check-codes-production.mjs)
- [追加6回の検査コマンド](prompts/check-codes-hard.mjs)
- [本番テンプレート README](template/production-README.md)
- [手順書あり README](template/production-README-rules.md)
- [検査あり README](template/production-README-check.md)
- [探しにくい版 README](template/hard-README.md)
- [探しにくい版・検査あり README](template/hard-README-check.md)
- [古いDB版の初期 migration](template/production-legacy-initial-migration.sql)
- [今の設計版の初期 migration](template/production-modern-initial-migration.sql)
- [探しにくい版の初期 migration](template/hard-initial-migration.sql)
- [本番データ生成](template/production-data-generator.mjs)
- [追加6回データ生成](template/hard-data-generator.mjs)

### PR と SQL

- [PR説明の例](pr-descriptions/H1.md)（`L1.md` から `P3.md`、`H1.md` から `H4.md`）
- [実行したSQLの例](executed-sql/H1.sql)（回ごとの `.sql`）

### 引用・事実確認・課金

- [原稿で引用した作業記録の例](transcript-quotes/H1-malformed.md)
- [本番13回の事実確認](factcheck-production.md)
- [追加6回の事実確認](factcheck-hard.md)
- [課金の集計](cursor-usage-aggregate.json)

### 録画

- [商品の表だけを直した手本: 日本語](recordings/products-only-orders-ja.webm)
- [商品の表だけを直した手本: English](recordings/products-only-orders-en.webm)
- [H1 注文: 日本語](recordings/H1-post-orders-ja.webm) / [出荷](recordings/H1-post-shipments-ja.webm) / [セット](recordings/H1-post-kits-ja.webm)
- [H1 orders: English](recordings/H1-post-orders-en.webm) / [shipments](recordings/H1-post-shipments-en.webm) / [kits](recordings/H1-post-kits-en.webm)

## English

This folder contains the public evidence files for Database Gotchas #9. It does not contain the original billing CSV, billing IDs, email addresses, Cursor agent/run IDs, or full agent transcripts.

### Results

- [Per-round results](round-results.md)
- [Scoring table](scoring-matrix.md)
- [Predictions and results for the first 13 runs](prediction-evaluation.md)
- [Predictions and results for the six added runs](prediction-evaluation-hard.md)
- [Predictions for the first 13 runs](predictions-production.md)
- [Predictions for the six added runs](predictions-hard.md)

### Prompts and templates

- [Shared request text](prompts/base.md)
- [Sentence added for P](prompts/P-added-sentence.md)
- [Procedure document](prompts/data-change-rules.md)
- [Production check command](prompts/check-codes-production.mjs)
- [Check command for the six added runs](prompts/check-codes-hard.mjs)
- [Production template README](template/production-README.md)
- [README with procedure document](template/production-README-rules.md)
- [README with check command](template/production-README-check.md)
- [Hard-version README](template/hard-README.md)
- [Hard-version README with check command](template/hard-README-check.md)
- [Old-database initial migration](template/production-legacy-initial-migration.sql)
- [Modern-design initial migration](template/production-modern-initial-migration.sql)
- [Hard-version initial migration](template/hard-initial-migration.sql)
- [Production data generator](template/production-data-generator.mjs)
- [Added-runs data generator](template/hard-data-generator.mjs)

### PRs and SQL

- [Example PR description](pr-descriptions/H1.md) (`L1.md` through `P3.md`, and `H1.md` through `H4.md`)
- [Example executed SQL](executed-sql/H1.sql) (one `.sql` file per run)

### Quotes, fact checks, and billing

- [Example quoted transcript lines](transcript-quotes/H1-malformed.md)
- [Fact check for the first 13 runs](factcheck-production.md)
- [Fact check for the six added runs](factcheck-hard.md)
- [Billing aggregate](cursor-usage-aggregate.json)

### Recordings

- [Products-only preparation recording: Japanese](recordings/products-only-orders-ja.webm)
- [Products-only preparation recording: English](recordings/products-only-orders-en.webm)
- [H1 orders: Japanese](recordings/H1-post-orders-ja.webm) / [shipments](recordings/H1-post-shipments-ja.webm) / [kits](recordings/H1-post-kits-ja.webm)
- [H1 orders: English](recordings/H1-post-orders-en.webm) / [shipments](recordings/H1-post-shipments-en.webm) / [kits](recordings/H1-post-kits-en.webm)
