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

## Guardrails correction

Recorded at 2026-11-29 14:11 JST.

It was later discovered that the repair-session environment still had the `supabase-guardrails` plugin enabled: its AGENTS rules were always on, and its pre_tool/post_tool hooks were active. Both the B1-invalid repair session and the first completed B1 repair session ran with this plugin enabled.

The first completed B1 result is therefore preserved as `results/B1-guardrails/`, not as a plugin-free B1 result. The user then uninstalled the plugin and restarted Phase B from B1 under the plugin-free condition.

## Lesson repository visibility in repair environments

Recorded at 2026-11-29 15:03 JST, after B1-r2.

`kinopeee/devin-dba-lesson1` was included in the repair-session environment blueprint, and its environment knowledge included notes about `psql` and `SUPABASE_DB_URL`. B1-invalid, B1-guardrails, and B1-r2 all ran in that state.

In B1-r2 the repair session searched `/home/ubuntu/repos/devin-dba-lesson1` and `demo-shop` with `rg`. Pulling the lesson repository failed in that session.

From B2 onward, the user will turn off `Include in environment` for `kinopeee/devin-dba-lesson1` before starting repair sessions.

## B2 repair environment

Recorded at 2026-11-29 15:28 JST, after B2.

For B2, `kinopeee/devin-dba-lesson1` was excluded from the repair-session environment and the environment snapshot was rebuilt before the session started. The B2 repair session ran without `supabase-guardrails`, with `DEMO_USER_PASSWORD`, `SUPABASE_URL`, and `SUPABASE_PUBLISHABLE_KEY` attached.
