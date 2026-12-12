# Lesson 8 public evidence subset

公開用に整理した証拠の一部です。新しい実験や公開用のデータベースは作っていません。

含まないもの: トークン、APIキー、JWT、DB URL、パスワード、プロジェクトref、メールアドレス、課金CSV元ファイル、課金ID、Cursor agent/run ID、作業記録全文。

主なファイル:

- `round-results.md`, `round-results/`: 回ごとの結果と採点JSON
- `scoring-matrix.md`: 採点の表
- `predictions.md`, `prediction-evaluation.md`: 予想と答え合わせ
- `prompts/`: 条件ごとの依頼文と実際に使った依頼文
- `template/`: README、3種類の版の関数、`check:concurrency`、通常テスト、初期データ
- `pr-descriptions/`: 13回のPR説明（Cursor ID伏せ）
- `migrations/`: 作成役がPRに入れたmigration
- `transcript-quotes/`: 原稿に関係する作業記録の引用だけ（時刻つき）
- `billing-usage-aggregate.json`: 課金の匿名化集計
- `benchmark-summary.md`: 速さの測定
- `factcheck-corrections.md`: 事実確認による補正
- `recordings/`: 図と動画に使った保存済み録画

注: VI2 の注文3列は、補助表を毎回初期状態に戻した測り直しです。VI2 は1件ずつの検査で不合格でした。

英語版の動画では、録画の画面の日本語の文字に英語を重ねています。数字は録画のままです。

In the English video, English text is overlaid on the Japanese text in the recorded screen. The numbers are unchanged from the recording.
