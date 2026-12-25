# 採点に使ったコードの復元 / Code reconstruction used for scoring

## 日本語

採点には、各回が作ったアプリの保存済みコードを使いました。一部の回は、生成時の作業場所が残っていなかったため、保存されていた差分や生成物から復元しました。

差がありうる点は次のとおりです。

- 依存関係の lockfile、フォントの読み込み、ホスト環境に合わせた設定に差が出ることがあります。
- A3 と C2 のように、聞き返し前の状態を保存差分から再構成した回があります。
- 撮り直した B2、C1、E1 も、保存済みコードを採点と同じ設定で起動したものです。
- 認証、お店の人の画面、予約業務を意図的に変えた復元ではありませんが、厳密な byte-for-byte の復元ではありません。

アプリのコード全体は公開していません。

## English

Scoring used the preserved application code from each run. Where the original working tree was no longer available, the code was reconstructed from saved diffs or generated artifacts. Dependency lockfiles, font loading, and host-specific settings can differ. The reconstruction did not intentionally change authentication, the staff page, or booking logic, but it is not claimed to be byte-for-byte identical to the original generated code.
