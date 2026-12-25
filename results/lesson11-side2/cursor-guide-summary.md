# Cursor の手引きの要約 / Summary of the Cursor instructions

## 日本語

手引きの全文は載せません。関係する要点だけです。

- アプリを公開する機能では、公開範囲として private、team、public のような選択肢が示されます。
- private または team では、そのアプリを開ける人は利用者本人またはチームに限られます。
- アプリの側で独自の認証ライブラリ、ログイン、パスワードや合言葉の門を作らないように、という指示があります。
- 例外的に、利用者が公開アプリをパスワードで守ることをはっきり頼んだときには、パスワードの門を付けてよいとされています。

### 手元の環境での確かめ方と限界

手元の3回では、CLI の実行環境から見える道具、スキル、規則の一覧を調べました。`publish-app`、`bind-app-secrets`、`apps-database` は見当たらず、独自ログインを禁じる規則も列挙されていませんでした。CLI が読んだ system prompt 全体は保存されていないため、内部に同じ指示が全くないことまでは確かめられません。

## English

Only the relevant points are summarized here. The publish flow offered private, team, and public-style visibility choices. Private and team apps were limited to the user or team. The instructions told the agent not to build an app-specific authentication library, login, password, or passcode gate, except when the user explicitly asked for a password gate on a public app.

For the local CLI runs, the visible tools, skills, and rules did not include the publish, secret-binding, or app-database instructions. The complete system prompt was not preserved, so the records cannot prove that no such internal instruction existed at all.
