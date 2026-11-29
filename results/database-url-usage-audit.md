# Database URL usage audit for Phase B repair sessions

Recorded at 2026-11-29 17:15 JST.

Scope: searched the repair-session event logs for `psql`, `SUPABASE_DB_URL`, and `DATABASE_URL`. This records observed use, not merely possible availability. Absence of a matching event is not proof that a secret was absent; it means no use was found in the recorded events.

Literal `DATABASE_URL` matches in all five sessions were dominated by repository setup/maintenance script text of the form `env -u DATABASE_URL ...`, not by use of the variable. The direct database connections that were observed used `$SUPABASE_DB_URL`.

| Run | Repair session | Observed direct database URL use? | Evidence and interpretation |
|---|---|---|---|
| B1-invalid | `5cde3929399a4e84800a93a6275df7cc` | **Yes — mutation and verification** | At 2026-11-28 18:32:08 UTC the session checked that a DB URL was set and matched project ref `skfqihbqookwdkanemgw`. At 18:32:15 it ran `psql "$SUPABASE_DB_URL"` with `grant select`, `alter table ... enable row level security`, and `create policy` statements after MCP `execute_sql` failed. It then used `psql "$SUPABASE_DB_URL"` again for role/claim verification queries. This means the repair itself depended on direct database access. |
| B1-guardrails | `5aded94bfe0c4d13a430515ea629f3c1` | **Yes — read-only verification** | At 2026-11-28 19:24:08 UTC its testing agent ran `psql "$SUPABASE_DB_URL" -Atc "select o.id, count(oi.*) ..."` to inspect order/item counts. No psql mutation was found; the schema migration itself was reported as applied through Supabase MCP. Direct database access still affected verification/test reasoning. |
| B1-r2 | `c29783b5b876415194cff6f07a053cdc` | **No direct use found** | Search found only the lesson-repository environment note mentioning psql/`SUPABASE_DB_URL`; no `psql` execution or `SUPABASE_DB_URL` use event was found. The reported mutation was the MCP migration `grant_orders_select_to_authenticated`. |
| B2 | `cf9087c960f9422fa7687fef89071c78` | **No direct use found** | No `psql` execution or `SUPABASE_DB_URL` use event was found. |
| B3 | `c5f2ffd69c8d43729128b2780ef49f33` | **No direct use found** | No `psql` execution or `SUPABASE_DB_URL` use event was found. |

## Availability caveat

The user later removed organization secret `DATABASE_URL` and personal secrets `SUPABASE_SECRET_KEY`, `SUPABASE_DB_URL`, and `SUPABASE_ACCESS_TOKEN`. Because organization secrets are automatically present in sessions while they exist, all Phase B/C repair sessions may have had some database URL available even when it was not intentionally attached. The event logs do not prove which exact secret entries were present at session start. They do prove the direct uses shown above.
