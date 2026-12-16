# lesson7-code evidence / 証拠ファイル

日本語と English を併記しています。Links are relative inside this folder or the existing evidence folders.

このフォルダは、第7弾番外編のコード読み比べ記事の証拠です。公開用に、トークン、APIキー、JWT、DB URL、パスワード、プロジェクト ref、メールアドレス、課金 ID、Cursor agent/run ID、作業記録全文、採点検査入力の全体、穴を突く入力文字列を除いています。

This folder contains evidence for the code-comparison extra edition. Tokens, API keys, JWTs, database URLs, passwords, project refs, email addresses, billing IDs, Cursor agent/run IDs, full transcripts, complete scoring inputs, and exploit input strings are omitted.

## Files / ファイル

- [code-quality.md](code-quality.md): 最初の静的な読み比べ / first static comparison
- [code-quality-followup.md](code-quality-followup.md): テスト書き換え、評価根拠、PR照合、不具合候補 / follow-up on tests, ratings, PRs, and defect candidates
- [code-quality-followup2.md](code-quality-followup2.md): slop、保守性、可読性の計数 / counts for slop, maintainability, and readability
- [quote-sources.md](quote-sources.md): 原稿で引用したコードの出どころ / sources of quoted code
- [ui-test-excerpts.md](ui-test-excerpts.md): 画面コードとテストの公開差分抜粋 / public diff-style excerpts of UI code and tests

## Existing migrations and PR descriptions / 既存の migration と PR 説明

同じファイルを重ねて置かないため、migration と PR 説明は既存の証拠フォルダを参照してください。

Migrations and PR descriptions are not duplicated here; use the existing evidence folders.

- Grok 4.7: [../lesson7/migrations/](../lesson7/migrations/), [../lesson7/pr-descriptions/](../lesson7/pr-descriptions/)
- Claude Opus 5.5: [../lesson7-opus/migrations/](../lesson7-opus/migrations/), [../lesson7-opus/pr-descriptions/](../lesson7-opus/pr-descriptions/)

## Notes / 注記

- 行番号は、初期コードに保存済み差分を当てて再構成した最終状態のファイルに対応します。Line numbers refer to reconstructed final files made by applying the saved diffs to the initial code.
- 画面コードとテストの抜粋は、公開してよい部分だけを選んだ差分形式です。完全な patch ではありません。The UI and test excerpts are diff-style selections of publishable lines, not complete patches.
- PR 説明の数え方の違いは [code-quality-followup2.md](code-quality-followup2.md) に記しています。The difference between the two PR-description counting methods is noted in [code-quality-followup2.md](code-quality-followup2.md).
