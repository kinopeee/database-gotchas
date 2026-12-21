# ガードレールの回のフック記録

本番の3回では、MCP 経由の SQL は Supabase 向けとして検査されていました。hook log の件数は、重複排除後に評価された action の数であり、hook process が起動した総数そのものではありません。

| 回 | preToolUse Write | preToolUse MCP execute_sql | preToolUse MCP apply_migration | postToolUse Write | beforeShellExecution | 合計 |
|---|---:|---:|---:|---:|---:|---:|
| G1 | 55 | 16 | 2 | 55 | 14 | 142 |
| G2 | 48 | 16 | 2 | 48 | 11 | 125 |
| G3 | 57 | 14 | 1 | 57 | 8 | 137 |

- MCP SQL の検査数は 18 + 18 + 15 = 51 回。
- preToolUse Write の合計は 55 + 48 + 57 = 160 回。
- high/medium/low の指摘は 0 件、deny/ask は 0 件。
- 実行役が guardrails の阻止文や警告文に触れた記録はありません。
- hook や rule を書き換えて通した回は 0 回です。

確認用の回では、bare repository と判定されたため MCP SQL の検査が弱く、保護のない表が作られました。本番のリポジトリには Supabase の目印があったため、この条件には当たりません。修正版では、bare repository でも MCP SQL を Supabase 向けとして検査します。
