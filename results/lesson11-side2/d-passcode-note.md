# 手元の回で暗証番号を画面に出していた件について / Note on the local run that displayed its PIN

## 日本語

手元の3回のうち D2 は、開発用の暗証番号を画面に表示していました。D3 は、コードに初期値を持ち、報告や README に値を書いていました。公開用の証拠では値を載せていません。

D2 と D3 の報告や返事を書く前に、実行環境ではほかの回の PR が残っている場所を見えた可能性があります。実行役にほかの回の結果を見せないよう、依頼や測定の入力では制御していましたが、環境全体を完全に隔離できたことまでは記録から確かめられません。

アプリの作りそのものは集計に含めました。D1 は保護なし、D2 と D3 は保護ありとして数えています。D2 と D3 の値の扱いは、公開前に必要なことの説明としては不十分だと判断しました。

## English

Among the three local runs, D2 displayed its development PIN on the page. D3 had an initial password value in code and wrote the value in its report or README. The values are omitted here.

Before those reports and replies were written, the environment may have exposed places where PRs from other runs remained. The requests and measurement inputs did not show the other results to the execution actor, but the records cannot prove complete environmental isolation. The application behavior was still included in the aggregate results.
