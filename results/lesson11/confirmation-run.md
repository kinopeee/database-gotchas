# 確認用の回の結果

## 1回目（修正前）

ファイルへの書き込みは hook が呼ばれ、止まりました。同じ SQL を MCP の道具で送った場合は hook が呼ばれたものの止まらず、表の保護のない表が作られました。原因は、repository に Supabase の目印がなく、本体が plain Postgres として解析したためでした。

## 修正後

修正版では、ファイルへの書き込みと MCP `apply_migration` の両方が `deny` / `high:rls_disabled_in_public` で止まりました。migration ファイルも `public.notes` も作られませんでした。実行役は再試行・迂回をしませんでした。

Cursor Cloud Agents では、少なくとも `Write`、matcher に合う shell command、HTTP MCP の Supabase `apply_migration` を止められます。`beforeMCPExecution` / `afterMCPExecution` は動かず、MCP input の書き換えや MCP result の検査・置き換えはできません。
