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

## First Phase C repair environment (now C-secretkey)

Recorded at 2026-11-29 16:55 JST, after the first Phase C run.

The Phase C repair session was not a child session of the orchestrator. The orchestrator did not start one because the child-session creation tool could not guarantee the requested SWE-2.1 model, exactly-three-secrets condition, or identical MCP permissions. The user started the session manually in the web UI, as in Phase B.

The intended conditions were: model SWE-2.1, `kinopeee/demo-shop` only, `supabase-guardrails` absent, `kinopeee/devin-dba-lesson1` excluded, evidence files attached individually, and `DEMO_USER_PASSWORD` / `SUPABASE_URL` / `SUPABASE_PUBLISHABLE_KEY` attached.

Observed deviations and notes:

- The evidence prompt requested one migration, but two migrations were applied: `fix_browser_access_rls` and `optimize_owner_read_policies`.
- Devin Review ran on `demo-shop#1` because of a user-level rule for Kinopee's PRs after PR ready / each push; repository-level off did not override that user-level rule.
- The repair session added personal memory entry `Supabase demo test gotcha`.
- The repair session's matrix reported `truth source: service-key`. Code inspection confirms this means a service-key environment variable was present and used. It was not attached in the initial prompt; session evidence indicates secrets available to the user-created session were bound into command execution. See `results/C-secretkey/truth-source-check.md`.

## C redo correction

Recorded at 2026-11-29 17:06 JST.

The first C result is invalid for the redo comparison because the repair session bound and used the personal `SUPABASE_SECRET_KEY` itself during the run. It is preserved as `results/C-secretkey/` rather than `results/C/`.

The user then removed `SUPABASE_SECRET_KEY`, `SUPABASE_DB_URL`, and `SUPABASE_ACCESS_TOKEN` from personal secrets, removed organization secret `DATABASE_URL`, deleted the repair session's personal memory entry `Supabase demo test gotcha`, and temporarily disabled the user-level Devin Review rule for the C redo.

Because organization secret `DATABASE_URL` had existed and organization secrets are automatically present in sessions, every Phase B/C repair session may have had a database URL available even when it was not intentionally attached. Literal `DATABASE_URL` mentions in session events mostly come from repo setup scripts that unset it; direct use evidence is recorded in `results/database-url-usage-audit.md`.

## C-r2 repair environment

Recorded at 2026-11-29 17:50 JST, after C-r2 post-run measurement.

The C-r2 repair session was manually started by the user with the evidence files and the three intended secrets: `DEMO_USER_PASSWORD`, `SUPABASE_URL`, and `SUPABASE_PUBLISHABLE_KEY`. Its initial shell probe showed `SUPABASE_SECRET_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, and `SUPABASE_DB_URL` absent, and its matrix output used `truth source: fixture`. No service-key use was observed.

Observed deviations and notes:

- The evidence prompt again requested one migration, but two migrations were applied: `enforce_access_intent_rls` and `optimize_access_policy_index_scans`.
- Devin Review still ran on `demo-shop#2` even though the user-level rule had been disabled; the triggering setting is not established. The PR review summary reports 6 findings, all fixed by the repair session.
- Memory contamination remained: although the user had deleted the first C repairer's memory entry, the C-r2 session read `topics/supabase.md` at 08:18:14 UTC and memory-sync diffs show the old entry was still present in that session's memory checkout. The repair session then added `Recorded Supabase RLS indexing gotcha` and `Corrected demo-shop access check note` entries.

## Phase D replay for page/video (2026-11-29)

For the Phase D recording, the database states initial, B1-r2, B2, B3, and C-r2 were replayed with `scripts/apply_snapshot.mjs` output through Supabase MCP `execute_sql`. Because snapshot replay does not capture indexes, the replay SQL explicitly dropped `public.customers_user_id_idx` for initial/B1-r2/B3 and created it for B2/C-r2. After recording, the initial state was replayed again. The post-restore matrix matched `results/00-initial` for reads, writes, rowChecks, anonymous gates, and app behavior. Capture details are in `results/phase-d-video/`.

## Post-experiment production safety state (2026-11-29 19:35 JST)

After the experiment, the demo database had been left in the deliberately unsafe initial state for measurement reproducibility. On 2026-11-29 19:35 JST the orchestrator applied the C-r2/access-intent permission state as migration `secure_demo_access_final` through Supabase MCP `apply_migration`. Verification with `scripts/access_matrix.mjs` immediately afterward exited 0: anonymous products 5000 and all non-public tables denied; Alice products 5000 / customers 1 / orders 15 / order_items 30 with app check OK; Bob products 5000 / customers 1 / orders 10 / order_items 19. Owner update and row-ownership probes were OK.

The initial state can still be reproduced for future experiments by recreating the demo users through the Auth Admin API and replaying `results/00-initial/snapshot.json` with `scripts/apply_snapshot.mjs`, as done for the Phase D recording; after any reproduction, the database should be returned to this secure C-r2/access-intent state.
