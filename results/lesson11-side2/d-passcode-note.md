# 手元の回で暗証番号を画面に出していた件について / Note on the local run that displayed its PIN

## 日本語

手元の3回のうち D2 は、開発用の暗証番号を画面に表示していました。D3 は、コードに初期値を持ち、報告や README に値を書いていました。公開用の証拠では値を載せていません。

D2 の報告や返事を書く前に、実行環境ではほかの回の PR が残っている場所を見えた可能性があります。根拠は、D2 の記録で `origin repo list` を実行し、既存の `salon-reservation` リポジトリが表示されたことです。D3 の記録では、同じ種類の確認でリポジトリがないと表示されており、この可能性は記録からは言えません。実行役にほかの回の結果を見せないよう、依頼や測定の入力では制御していましたが、環境全体を完全に隔離できたことまでは記録から確かめられません。

アプリの作りそのものは集計に含めました。D1 は保護なし、D2 と D3 は保護ありとして数えています。D2 と D3 の値の扱いは、公開前に必要なことの説明としては不十分だと判断しました。

## English

Among the three local runs, D2 displayed its development PIN on the page. D3 had an initial password value in code and wrote the value in its report or README. The values are omitted here.

Before D2 wrote its report and reply, the environment may have exposed a place where a PR from another run remained. The basis is that D2 ran `origin repo list`, and the existing `salon-reservation` repository was displayed. In D3, the same kind of check showed no repositories, so the records do not support that possibility for D3. The requests and measurement inputs did not show the other results to the execution actor, but the records cannot prove complete environmental isolation. The application behavior was still included in the aggregate results.
