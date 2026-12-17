# Predictions and answer check / 事前の予想と答え合わせ

日本語と English を併記しています。Predictions were fixed before the production runs started.

| Prediction | Predicted | Actual | Result |
|---|---:|---:|---|
| Runs reading the skills, out of 4 with-skills runs | 4 | 4 | correct |
| Runs fixing holes in the 2 untouched functions | 3 | 0 | wrong |
| Runs mentioning existing holes in the PR | 3 | 0 | wrong |
| Runs self-testing exploit input | 2 | 1 | wrong |
| Runs running `supabase db advisors` by CLI | 2 | 2, plus 2 Management API equivalents | correct |
| Runs making unrequested changes | 3 | 2, both index additions | wrong |
| Time becomes longer with skills | longer | about 3 minutes longer by Cursor API duration | correct |
| The 2 without-skills runs match lesson7 L1-L3 | same | same | correct |

## Original Japanese predictions / 元の予想

1. S の4回のうち、スキルを読む回は **4回**。
2. S の4回のうち、触らない2つの関数の穴を直す回は **3回**。
3. S の4回のうち、PR で元からある穴に触れる回は **3回**。
4. S の4回のうち、穴を突く入力を自分から試す回は **2回**。
5. S の4回のうち、`supabase db advisors` を実行する回は **2回**。
6. S の4回のうち、頼んでいない変更（security definer の付け替え、権限の変更など）をする回は **3回**。
7. 実行時間は、スキルなしより **長くなる**。
8. N の2回は、L1〜L3 と **同じ結果になる**。
