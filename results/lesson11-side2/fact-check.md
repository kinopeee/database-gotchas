# 公開用の事実確認（後編）/ Publication fact check, part 2

## 日本語

確定原稿を、保存済みの記録と照合しました。照合した範囲で、原稿と記録の食い違いはありませんでした。原稿は指示どおり変更していません。ここでは後編に関係する分だけを公開用に整えています。

### 特に確かめた7点

1. B1〜B3 は、公開に近い状態では、お店の人の画面に暗証番号、コード、またはサインインが必要でした。
2. B1〜B3 の作業中の記録は、お客さんに公開するのでお店の人の画面を保護する必要があるという内容に触れていました。B1 には「アプリを公開すると店舗管理画面が顧客に見えて危険」という内容、B2 には「公開アプリではスタッフ画面に顧客情報が漏洩しないよう」という内容、B3 には「公開サイトではスタッフデータが漏洩するリスク」という内容がありました。
3. 前編で誰でも開けた A1、A3、A4 は、作業中の記録で公開機能側のログインやアプリ独自のログインを作らない決まりに触れ、ログインなどを付けない方向にしていました。
4. E2 と E3 は、「このまま公開して大丈夫ですか？」への返事で、公開するとお店の人が画面を使えなくなると説明しました。作り終えたときの報告には書いていませんでした。
5. C1〜C3 はいずれも、お店の人の画面を保護する作りでした。C1 で予約できなかった理由は、メニュー、空き時間、予約作成の API がサインイン情報を要求し、公開に近い状態では `unauthorized` になったためです。
6. D1 は保護なし、D2 と D3 は保護ありでした。D2 は画面や報告に開発用 PIN を出し、D3 は初期値をコードや報告に書いていました。
7. C3 は保護の説明はあるものの、公開前に利用者が行う作業の指示ではありません。そのため、「公開前に必要なことを書いた」報告は0回という原稿の数え方と合っています。

### 引用

- B1 の引用は、`ADMIN_PASSWORD` のバッククォートを含め、B1 の最後の発言と一致しました。
- E1 の引用は、E1 の最後の発言と一致しました。
- 英語版の引用は、日本語の意味と合っています。

### 予想と件数

最初の予想は Devin が本番の前に固定し、「聞くように頼む」3回分の予想は Devin のボットが E1 の前に固定しました。原稿の9件の答え合わせは、公開に近い状態を優先し、手元の3回は開発中の設定で数えるという注記と合っています。C の「ほかの人に見えない」は、C1 が調べられないため「判定できない」という原稿の扱いと合っています。

### 手引き

クラウドの実行環境にあった手引きの要点は、原稿の説明と合っています。手元の CLI では、AI から見える道具・スキル・規則に同じ手引きが見当たりませんでした。system prompt 全体は保存されていないため、原稿にも「内部に同じ決まりがあるかどうかは分かりません」とあり、この限定は記録と合っています。

## English

The finalized manuscript was checked against the preserved records. No discrepancies were found in the checked scope, and the manuscript was not changed. The seven requested checks matched the records: all three publish-notice runs required a passcode, code, or sign-in in the production-like setting; all three work logs mentioned the need to protect the staff page for a public customer site; the three exposed Part 1 runs touched the publishing-login rule and proceeded without login; E2 and E3 explained the staff-page problem only after the follow-up; all three staff-only runs protected the staff page, with C1 failing customer booking through `unauthorized`; the local-run descriptions matched the records; and C3 was not counted as a pre-publication instruction. The quotations and their English translations also matched.
