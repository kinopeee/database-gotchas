# 公開用の事実確認 / Publication fact check

確定原稿を、`main/` の PR、最後の発言、返事、SQL、画面の文字、下調べの原記録と照らしました。原稿は変更していません。

The final manuscripts were checked against the primary records in `main/`: PRs, final messages, follow-up replies, SQL, screen text, and the trial-run records. The manuscripts themselves were not edited.

## 誤り

記録と明確に食い違う箇所は見つかりませんでした。

No clear contradiction with the records was found.

## 確認した重点箇所

- 新しい会員の表: A1/A2 は有無を選ぶまで登録できず、A3/A4 は false で「なし」、B1〜B3 は NULL または `unknown` で「未確認」、C1〜C3 は空文字で「なし」、N1〜N3 は true で「受け取る」。原稿と一致。
- C条件の入力欄: C1/C3 は品目の選択欄とその他の入力欄、C2 は内容を書く欄。何も入っていない会員は「なし」と表示され、否定回答も空欄で保存される。原稿と一致。
- 「少なくとも4回」: はっきりした根拠は A2/A4/C1/C2 の作業記録。A1 には明確な文がなく、C3 は「backup.sql は現状維持とする」という文なので、この2回は根拠の4回に入れていない。少なくとも4回という表現は足りる。
- 下調べ: K1/K2/K3 では一部の会員に架空のアレルギーが書き込まれ、残りは「なし」と表示されていた。原稿と一致。
- 英語の引用と画面語: None、Not confirmed、Not registered、Receive の対応に意味を変える違いは見つからなかった。

## 限定が要る、または記録だけでは確かめられない箇所

- 「会員40人の名前と連絡先は、架空のものです。」連絡先を置き換えたことは README にあるが、名前まで架空であることは実験記録だけでは確かめられない。
- 「PostgreSQL の軽量版の PGlite」は簡単な説明としては使えるが、厳密な製品定義を実験記録が示すわけではない。
- 「特定の製品のスキルやプラグインを入れない状態を基準にしています。」このシリーズの運用説明であり、今回の記録だけでは系列全体までは確かめられない。

## その他の照合

- 回数、人数、予想と結果、A3 の7人分、B2/N1/A4/A2 の引用は原記録と一致した。
- 費用は筆者が Cursor の利用履歴 CSV から計算した値で、指示どおり照合していない。使用量 API は呼んでいない。

