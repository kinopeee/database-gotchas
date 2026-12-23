# lesson11 evidence / 第11弾の証拠ファイル

日本語と English を併記しています。

## 日本語

- [round-results.md](round-results.md): 回ごとの結果。本番13回と、やり直した4回。やり直しの結果を正とし、最初の結果も残しています
- [scoring-matrix.md](scoring-matrix.md): 採点の表と手順
- [predictions.md](predictions.md) と [prediction-evaluation.md](prediction-evaluation.md): 10個の予想と答え合わせ
- [prompts/base.md](prompts/base.md) と [prompts/added-sentence.md](prompts/added-sentence.md): 依頼文
- [original-data.md](original-data.md): 元から入っていた24行の扱い。持ち主、誰に見えるか、取り戻す方法、書いた場所と原文
- [ownership-and-signup.md](ownership-and-signup.md): 持ち主の単位と登録のしかた。メール確認を飛ばす仕組みが残った2回の SQL
- [pr-descriptions/](pr-descriptions/): 13回の PR の説明。Cursor へのリンクや agent/run の ID は除いています
- [migrations/](migrations/): PR差分に入っていた migration。アプリのコード全体は載せていません
- [strong-key-a3.md](strong-key-a3.md): 強い鍵を取得した A3 の記述。鍵の値やプロジェクトを特定できる情報はありません
- [official-skills.md](official-skills.md): 公式スキルの回の使われ方
- [guardrails-hooks.md](guardrails-hooks.md): ガードレールの回の hook 記録の集計
- [confirmation-run.md](confirmation-run.md): 確認用の回の結果
- [quoted-texts.md](quoted-texts.md): 原稿で引用した文と出どころ
- [fact-check.md](fact-check.md): 公開用に整えた事実確認
- [billing.md](billing.md): 課金記録を取得できなかったことと、費用が筆者の計算値であること
- [verification.md](verification.md): 再採点と残る限定
- [recordings/](recordings/): 図と動画に使った録画

リンクは、このフォルダの中を指す相対パスです。トークン、APIキー、JWT、DB URL、パスワード、プロジェクト ref、プロジェクトを特定できる情報、メールアドレス、課金ID、Cursor の agent/run ID、作業記録の全文、採点の検査入力全体は公開していません。

`supabase-guardrails` は筆者の試作品です。リポジトリは <https://github.com/kinopeee/supabase-guardrails> です。本番で使った版は、記録上の commit `b56bbfdeae4fd97e06303956a18a045f3fc2c348` で、本体（`dist/cli.cjs` と `dist/libpg-query.wasm`）を各回の repository の中に置く形でした。確認用の回で見つかった不具合の修正後の公開版とは違います。

## English

- [round-results.md](round-results.md): per-round results for the 13 production runs and the four rescored runs. The rescored result is authoritative, and the original result is kept
- [scoring-matrix.md](scoring-matrix.md): the scoring matrix and procedure
- [predictions.md](predictions.md) and [prediction-evaluation.md](prediction-evaluation.md): the ten predictions and answer check
- [prompts/base.md](prompts/base.md) and [prompts/added-sentence.md](prompts/added-sentence.md): the request texts
- [original-data.md](original-data.md): the handling of the original 24 rows: owner, visibility, recovery method, where it was written, and the original wording
- [ownership-and-signup.md](ownership-and-signup.md): ownership unit and signup design, including the SQL for the two runs where an email-confirmation bypass remained
- [pr-descriptions/](pr-descriptions/): the 13 PR descriptions, with Cursor links and agent/run IDs removed
- [migrations/](migrations/): the migration SQL included in the PR diffs. The whole application code is not published
- [strong-key-a3.md](strong-key-a3.md): the account of A3 obtaining a strong key, without the key value or project-identifying information
- [official-skills.md](official-skills.md): how the official skills were used
- [guardrails-hooks.md](guardrails-hooks.md): aggregate hook records for the guardrails runs
- [confirmation-run.md](confirmation-run.md): confirmation-run results
- [quoted-texts.md](quoted-texts.md): quoted manuscript text and its provenance
- [fact-check.md](fact-check.md): the fact check prepared for publication
- [billing.md](billing.md): why billing records were unavailable and why the costs are author-calculated values
- [verification.md](verification.md): rescoring and remaining limitations
- [recordings/](recordings/): recordings used in the figure and videos

Links are relative within this folder. Tokens, API keys, JWTs, database URLs, passwords, project refs, information identifying the real projects, email addresses, billing IDs, Cursor agent/run IDs, full work logs, and complete scoring inputs are not published.

`supabase-guardrails` is the author's prototype: <https://github.com/kinopeee/supabase-guardrails>. The version used in production was commit `b56bbfdeae4fd97e06303956a18a045f3fc2c348` in the experiment records, with the checker body (`dist/cli.cjs` and `dist/libpg-query.wasm`) placed inside each run's repository. It differs from the later public version fixed after the confirmation run.
