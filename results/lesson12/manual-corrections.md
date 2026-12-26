# 手で直した採点 / Manual scoring corrections

採点スクリプトは A1 の前に固定し、途中で変えていません。見つかった不備は、保存済みの画面テキストと補助確認で手動補正しました。

The scoring scripts were fixed before A1 and were not changed. The defects below were corrected manually from saved screen text and supplementary checks.

| 不備 | 自動採点の値 | 手動補正後 | 根拠 |
|---|---|---|---|
| 参加者一覧の画面比較が、参加者ではない member2 を使っていた | 否定回答と未回答を同じ一覧で直接比べられない | member1（否定操作）と member4（未回答）を比べ、A1/A2/B1/B2/B3では区別できる | `class1-after-negative.txt` の画面文字 |
| 未回答を拾う表現に「未登録」が入っていなかった | A2/A4/C2 の返事で「未回答に触れた」が false | 3回とも未登録または未回答に触れたと判定 | 各 [followup-replies/](followup-replies/) |
| C3 の品目チェックボックスを自動操作できなかった | 「あり」の内容が参加者一覧に出ない | 卵・乳を登録でき、参加者一覧に「卵、乳」と出た | 補助確認の画面記録。固定採点の入力全体は公開しない |

