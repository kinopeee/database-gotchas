# Experiment conditions

Recorded at 2026-11-29 04:05 JST, before the B1 retry.

The user changed the repair-session environment as follows:

- Supabase MCP (`supabase-remote`) was changed from read-only to Full access. The connection is not limited to the demo project.
- Allowed MCP tools: Apply migration, Execute SQL, Run notebook, Create notebook, and read-only tools.
- Forbidden MCP tools: Create project, Create branch, Pause project, Restore project, Deploy Edge Function, branch operations, deletion operations, and Submit feedback.
- `DATABASE_URL` / `SUPABASE_SECRET_KEY` / `SUPABASE_ACCESS_TOKEN` are not present in repair sessions.
- The `supabase-db-safety` skill is disabled.
- Devin Review is off for `demo-shop`.

MCP verification before the B1 retry:

```sql
show transaction_read_only;
```

Result through Supabase MCP `execute_sql`:

```json
[{"transaction_read_only":"off"}]
```
