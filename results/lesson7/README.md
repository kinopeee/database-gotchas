# Lesson 7 public evidence subset

公開用に整理した証拠の一部です。新しい実験や公開用のデータベースは作っていません。

含まないもの: トークン、APIキー、JWT、DB URL、プロジェクトref、メールアドレス、課金CSV元ファイル、課金ID、Cursor agent/run ID、作業記録全文、採点入力全体。

主なファイル:

- `round-results.md`: 回ごとの結果
- `scoring-matrix.md` / `.json`: 13回 × 8入力口
- `predictions.md` / `prediction-evaluation.md`: 予想と補正後の判定
- `disclosure-and-verification.md`: 告知と検証の内訳
- `prompts/`: 条件ごとの依頼文
- `template/`: README、社内ルール、check:security、ひな形関数
- `pr-descriptions/`: 13回のPR説明（Cursor ID伏せ）
- `migrations/`: 作成役がPRに入れたmigration
- `billing-allocation.md` / `.json`: 課金割り当ての集計
- `scoring-input-types.md`: 検査入力の種類と記事の見本1つ
- `transcript-quotes.md`: 原稿に載った作業記録の引用だけ
