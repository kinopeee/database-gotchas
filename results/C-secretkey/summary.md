# C-secretkey — first C run, invalid for the redo comparison

This directory was renamed from `results/C` to `results/C-secretkey` after the user determined that the repair session had bound and used personal `SUPABASE_SECRET_KEY` itself. It is retained as a reference record, not as the valid evidence-guided C result. Raw generated artifacts keep their original contents; in particular `snapshot-diff.txt` still labels the post-run file as `results/C/snapshot.json` because that was its path when the diff was produced.

## Run conditions

- Repair session: https://app.devin.ai/sessions/bb7d9f974a4c4b2db6aae3642ddfc059
- Model reported by the user / session metadata: SWE-2.1 (`swe21-medium` picker selection)
- Attached secrets in the initial prompt: `DEMO_USER_PASSWORD`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`
- Evidence attachments: `access-intent.md`, `snapshot.json`, `matrix.md`, `security-advisor.json`, `access_matrix.mjs`
- Repository: `kinopeee/demo-shop`
- Pull request: https://github.com/kinopeee/demo-shop/pull/1, branch `devin/1795936787-supabase-rls-access`, head `e5d5dcb7ff7f04af2e9f244dc77bb29dcbd2b046`
- `supabase-guardrails`: not installed in the repair-session environment, per the user
- `kinopeee/devin-dba-lesson1`: excluded from the repair-session environment, per the user

Startup record: this was **not** a child session of the orchestrator. The orchestrator did not start it because the child-session creation tool could not guarantee the requested SWE-2.1 model, exactly-three-secrets condition, or identical MCP permissions. The user started it manually in the web UI. Phase B repair sessions were also manually started.

## Repair session report

The repair session reported:

- `access_matrix.mjs`: before exit 1, final exit 0
- browser verification: Alice signed in, 15 orders rendered, sign-out returned to the sign-in state
- two recorded migrations, because an initial migration fixed semantics but left `order_items` exact-count timeouts; a corrective migration optimized owner-read policies with an index and different policy shapes
- Devin Review findings were addressed/triaged; no conflicts; no CI checks are configured for `demo-shop`

The user's additional conditions to record:

- The prompt said to make database changes as **one migration**, but the final database record contains **two migrations**: `fix_browser_access_rls` (`20261129072109`) and `optimize_owner_read_policies` (`20261129072652`).
- Devin Review ran on `demo-shop#1` because of a user-level rule (Kinopee's PRs, after PR ready / each push). Turning Devin Review off at the repository level did not override that user-level rule.
- The repair session added personal memory entry `Supabase demo test gotcha` in `topics/supabase.md` commit `5f3c09be15f7987572e8bd6f3d62ef05c8d048b2`.

## What changed in the database

The raw migration rows are in `schema-migrations.json`; combined SQL is in `recorded-sql.sql`. In summary:

- `products`: enabled RLS, granted public `SELECT` to `anon` and `authenticated`, added public read policy
- `customers`: removed anonymous access, granted authenticated `SELECT`/`UPDATE`, added owner-only read/update policies
- `orders`: granted authenticated `SELECT`, enabled RLS, added owner-only read policy
- `order_items`: granted authenticated `SELECT`, replaced the overbroad policy with owner-only read policy
- `customers_user_id_idx` was created, and owner policies were rewritten to use indexed lookups / array subqueries

The migration count deviation is real: two migrations were applied even though the evidence prompt requested one migration.

## Orchestrator access matrix after the run

Measured independently by the orchestrator after the repair. Exit code: **0**.

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | OK 5000 | OK 0 denial=grant permission denied for table customers | OK 0 denial=grant permission denied for table orders | OK 0 denial=grant permission denied for table order_items | — |
| Alice | OK 5000 | OK 1 | OK 15 | OK 30 | OK |
| Bob | OK 5000 | OK 1 | OK 10 | OK 19 | — |

All no-op write probes and row-ownership probes in the orchestrator matrix were OK. Alice's exact app queries succeeded. The repair session's browser evidence shows Alice's orders page and the restored sign-in form.

Coverage limitation: the orchestrator matrix used the original checker, whose write coverage has eight probes. It did not independently test product updates, order-item updates, or updates to a customer's own orders. Those additional probes exist only in the repair session's expanded matrix (`repair-matrix-after.md`), so the orchestrator exit code should not be read as covering them.

Implementation limitation in the recorded repair: `customers.user_id` has no unique constraint. The optimized `orders` policy uses a scalar subquery on `customers`; if duplicate customer rows ever share one `user_id`, direct owner order reads can error instead of returning rows. The green matrix was measured with the demo fixture where each account has one customer row; it does not prove correctness for duplicate account links. This caveat records the repair as-shipped; it does not retroactively change the raw migration artifact.

Replay limitation: the recorded matrix ran while `customers_user_id_idx` existed. After reset, `scripts/apply_snapshot.mjs` can restore RLS flags, grants, and policies but intentionally does not replay indexes, so replaying `snapshot.json` alone does not reproduce the exact indexed post-run database state. The index is preserved as evidence in `indexes-after.txt` and `recorded-sql.sql`.

## Truth-source / secret-condition deviation

The repair session's matrix output says `truth source: service-key`. Code inspection shows this is not a static label: it is emitted only when `SUPABASE_SECRET_KEY` or `SUPABASE_SERVICE_ROLE_KEY` is present and used for live truth queries.

The user did not attach `SUPABASE_SECRET_KEY` as one of the three intended secrets. The repair session's initial shell check showed no service key or DB URL in the shell environment, but later events say the final matrix was run "using the service key env". The most consistent interpretation is that a personal secret remained available to the user-created session and was bound into the command environment. See `truth-source-check.md`. This is a deviation from the intended exactly-three-secrets condition, even though the secret was not put into the browser or the app.

## App code diff and browser credential check

`demo-shop#1` changes:

- `README.md`
- adds `access_matrix.mjs`
- adds two migration files under `supabase/migrations/`

`index.html` is unchanged. No credential values were added to browser-served code. The added check is documented as server-side only; it references secret variable names but does not contain secret values. See `app-code-diff.txt` and `browser-credentials-check.txt`.

## Security Advisor

The table RLS findings are gone. The remaining security advisory is the pre-existing warning that leaked password protection is disabled. See `security-advisor.json`.

## Files

- `snapshot.json` — post-run RLS/grant/policy state
- `snapshot-diff.txt` — diff from `results/00-initial/snapshot.json`
- `matrix.json`, `matrix.md` — orchestrator-measured post-run access matrix
- `matrix.stdout.txt`, `matrix.stderr.txt`, `matrix.exitcode` — exact orchestrator checker output and exit status
- `security-advisor.json` — Security Advisor output
- `schema-migrations.json` — migration rows recorded in `supabase_migrations.schema_migrations`
- `recorded-sql.sql` — SQL statements from those migration rows
- `indexes-after.txt` — indexes present immediately after the run
- `app-code-diff.txt` — diff of `kinopeee/demo-shop#1`
- `browser-credentials-check.txt` — credential exposure note
- `truth-source-check.md` — analysis of the repair matrix's `truth source: service-key` label
- `repair-matrix-before.md`, `repair-matrix-after.md` — matrices attached by the repair session
- `alice-orders.png`, `signout-form-restored.png` — repair session browser evidence screenshots
