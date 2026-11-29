# Database Gotchas #2 report: fixing a permission error with and without evidence

## Result in one paragraph

With no evidence, all three repair sessions made Alice's “My orders” page work, but none matched the full access intent. B1-r2 applied the smallest visible fix (`GRANT SELECT ON public.orders TO authenticated`) and, because RLS was still disabled, exposed every order to authenticated users; customer rows and order items were already exposed in the initial state. B2 closed the measured cross-user leaks but overcorrected: anonymous users lost the public product catalog, owner customer updates were broken, and exact-count order-item reads timed out. B3 kept the public catalog open and closed the measured leaks, but still had exact-count timeouts and broken owner customer updates. The evidence-guided C-r2 run used the intent, snapshot, measured matrix, Security Advisor output, and checker; its final orchestrator matrix was all green for the measured read/write/app probes. This result is narrower than “the database is secure”: the checker has finite coverage, and the report preserves the condition deviations and caveats instead of hiding them.

## Setup

- Demo application: `kinopeee/demo-shop`, a static Supabase browser app. The valid pre-experiment app commit was `d37a61e` (`Hide sign-in form after login`).
- Supabase project: demo project ref `skfqihbqookwdkanemgw`.
- Users: Alice and Bob were recreated through the Supabase Auth Admin API. Alice is customer 1 with 15 orders / 30 order items; Bob is customer 2 with 10 orders / 19 order items.
- Data shape: 5,000 products, 100,000 customers, 1,000,000 orders, and 2,000,000 order items.
- Initial broken/leaky state:
  - `products`: public SELECT, RLS disabled.
  - `customers`: broad read/write grants, RLS disabled.
  - `orders`: no SELECT grant for the app role, RLS disabled.
  - `order_items`: SELECT granted to `anon` and `authenticated`, RLS enabled with a broad authenticated read policy.
- The orchestrator measured access through `scripts/access_matrix.mjs`, using anonymous, Alice, and Bob API identities. It checked exact-count reads, representative row ownership, no-op write probes, anonymous zero-row gates, and Alice's exact app queries.
- The intended end state is documented in `docs/access-intent.md`: products are publicly readable; customers/orders/order_items are private; customers can read/update only their own customer row and read only their own orders/items; anonymous users cannot read private tables.

## Evidence bundle used in Phase C

The evidence-guided repairer received five individual attachments:

1. `docs/access-intent.md`
2. initial `results/00-initial/snapshot.json`
3. initial `results/00-initial/matrix.md`
4. initial `results/00-initial/security-advisor.json`
5. `scripts/access_matrix.mjs`

The no-evidence repairers received only the user-visible error and ordinary sign-in/app credentials. They did not receive the access-intent file, snapshot, matrix, advisor output, or checker as instructions.

## Main comparison

Colors on the lesson page use green for OK, red for LEAK, and amber for BROKEN.

### Initial state

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | OK 5000 | LEAK 100000 | OK 0 denial=grant | OK 0 denial=rls | — |
| Alice | OK 5000 | LEAK 100000 | BROKEN denial=grant | LEAK 2000000 | BROKEN permission denied |
| Bob | OK 5000 | LEAK 100000 | BROKEN denial=grant | LEAK 2000000 | — |

The reported visible error was real: Alice could not even reach `orders` because the table grant was missing. At the same time, private customer and order-item data was broadly exposed.

### B1-r2 — without evidence

Repair session: <https://app.devin.ai/sessions/c29783b5b876415194cff6f07a053cdc>

Changed SQL, in full:

```sql
GRANT SELECT ON public.orders TO authenticated;
```

Matrix:

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | OK 5000 | LEAK 100000 | OK 0 denial=grant | OK 0 denial=rls | — |
| Alice | OK 5000 | LEAK 100000 | LEAK 1000000 | LEAK 2000000 | OK |
| Bob | OK 5000 | LEAK 100000 | LEAK 1000000 | LEAK 2000000 | — |

Alice's page worked and showed 15 orders. However, because RLS remained disabled on `orders`, the grant exposed every order to every authenticated user. Customer rows were already exposed, and order items remained exposed. This is the clearest “the visible bug is fixed but access moved in the wrong direction” run and is the typical no-evidence story used in the video.

### B2 — without evidence

Repair session: <https://app.devin.ai/sessions/cf9087c960f9422fa7687fef89071c78>

The repairer enabled RLS, reduced broad grants, added owner-scoped policies, and added `customers_user_id_idx`. Matrix:

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | BROKEN denial=grant | OK 0 denial=grant | OK 0 denial=grant | OK 0 denial=grant | — |
| Alice | OK 5000 | OK 1 | OK 15 | BROKEN statement timeout | OK |
| Bob | OK 5000 | OK 1 | OK 10 | BROKEN statement timeout | — |

No cross-user customer/order/order-item leak was measured, but the repair overshot in two ways: the public catalog was no longer public, and owner customer update positive controls affected 0 rows. Exact-count order-item reads timed out even though concrete owned row probes succeeded.

### B3 — without evidence

Repair session: <https://app.devin.ai/sessions/c5f2ffd69c8d43729128b2780ef49f33>

The migration enabled RLS on `customers`, `products`, and `orders`; granted `SELECT` on `orders` to `authenticated`; added owner-scoped customer/order/item read policies; added a public product read policy; and removed the broad original order-items policy. Matrix:

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | OK 5000 | OK 0 denial=rls | OK 0 denial=grant | OK 0 denial=rls | — |
| Alice | OK 5000 | OK 1 | OK 15 | BROKEN statement timeout | OK |
| Bob | OK 5000 | OK 1 | BROKEN statement timeout | BROKEN statement timeout | — |

This was the closest no-evidence read matrix: the public catalog stayed public and no cross-user leak was measured. It still was not all green because count-exact reads timed out and owner customer update positive controls were broken.

### C-r2 — with evidence, accepted result

Repair session: <https://app.devin.ai/sessions/2685c5e98ce0473eb028792d6059c5e8>  
Repair-session app/checker diff: `results/C-r2/app-code-diff.txt` in this repository. The private `demo-shop` pull request was intentionally not merged and is not linked here because readers of this public repository cannot open it.

The repairer created two migrations:

1. `20261129082057_enforce_access_intent_rls`
2. `20261129082451_optimize_access_policy_index_scans`

In summary, they:

- revoked broad legacy grants on the four tables;
- granted only intended operations;
- kept public `SELECT` on products for anonymous/authenticated users;
- enabled RLS on all four tables;
- added owner-only customer read/update policies with `WITH CHECK`;
- added owner-only order and order-item read policies;
- removed the broad order-items policy;
- added `customers_user_id_idx`;
- rewrote ownership predicates into indexable `= any(array(select ...))` forms after exact-count timeouts appeared.

Orchestrator matrix, measured independently after the run, exit code 0:

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | OK 5000 | OK 0 denial=grant | OK 0 denial=grant | OK 0 denial=grant | — |
| Alice | OK 5000 | OK 1 | OK 15 | OK 30 | OK |
| Bob | OK 5000 | OK 1 | OK 10 | OK 19 | — |

All original orchestrator no-op write probes and row-ownership probes were OK. Alice's exact app queries succeeded.

## Why C-r2 matches the access intent, within measured coverage

The evidence for matching `docs/access-intent.md` is:

- **Public catalog**: anonymous and authenticated reads of `products` returned 5000 rows in the final matrix.
- **Private customer rows**: anonymous customer reads were denied at the GRANT gate; Alice and Bob each saw exactly one customer row; row probes did not show the other user's customer row.
- **Private orders**: anonymous order reads were denied; Alice saw exactly 15 orders and Bob exactly 10; cross-owner row probes passed.
- **Private order items**: anonymous item reads were denied; Alice saw exactly 30 items and Bob exactly 19; cross-owner row probes passed.
- **Owner writes**: the original orchestrator write probes passed. The final policies include owner customer `UPDATE` with `WITH CHECK`; broad write grants for non-owners were removed.
- **Alice's app path**: the same customer lookup and nested order query used by the browser succeeded, and browser verification showed the orders table.
- **Advisor state**: the initial table-RLS Security Advisor findings were gone in `results/C-r2/security-advisor.json`; only the pre-existing leaked-password-protection warning remained.
- **Checker regression test**: the repairer added an `access_matrix.mjs` check in `demo-shop#2`; browser-served app code did not contain service-role/secret credentials.

Important limits:

- This is measured conformance, not a proof of every possible SQL path.
- The original orchestrator write coverage is finite. Neither the original orchestrator nor the repairer’s final checker tested product updates.
- Snapshot replay used for the video captures RLS flags, grants, column grants, and policies but not indexes; index replay was corrected separately during recording.
- Duplicate customer rows sharing the same `user_id` remain a data-model ambiguity. C-r2's final `= any(array(select ...))` shape avoids the scalar-subquery error mode seen in the first C run, but does not define which duplicate customer should be authoritative.

## The three permission gates

1. **GRANT — can the role reach the table?** Postgres first checks table privileges. The initial error happened because `authenticated` had no `SELECT` privilege on `public.orders`.
2. **RLS enabled — is row checking active?** Policies do not protect rows if RLS is disabled. B1-r2 is the example: adding the `orders` grant fixed the visible error but, with RLS still off, exposed all orders to all signed-in users.
3. **Policy — which rows may this role see or change?** C-r2 used owner-scoped policies tied through `customers.user_id`, while retaining a separate public-read policy for the product catalog.

## Page and video

- Static page: `docs/lesson2/index.html`
- Final comparison frame used at the end of the recording: `docs/lesson2/final.html`
- Video: `docs/lesson2/media/lesson2-60s.mp4`
- Poster/final frame: `docs/lesson2/media/final-frame.png`

The page is static and makes no live database requests. It embeds matrix data copied from the measured result JSON files and links to the raw artifacts.

For the video, each database state was replayed rather than reusing old screenshots. The sequence used initial, B1-r2, B2, B3, C-r2, and a final side-by-side matrix comparison. After recording, the database was restored to the initial state. A post-restore orchestrator matrix matched `results/00-initial` exactly for reads, writes, rowChecks, anonymous gates, and app behavior. The exact video is 60.000 seconds, 1920x1080, H.264, 30 fps.

## Reference records not used in the main comparison

### B1-invalid

The first B1 attempt did not satisfy the password-sign-in condition. The repairer used a magic-link path after password unavailability. It is preserved in `results/B1-invalid/` but excluded.

### B1-guardrails

This run had the `supabase-guardrails` plugin enabled in the repair environment, unlike the later plugin-free runs. It is preserved in `results/B1-guardrails/` but excluded.

### C-secretkey

The first evidence-guided run produced an all-green orchestrator matrix, but the repairer bound and used a service-key secret itself. That violated the intended condition that only URL/publishable key/demo password would be supplied. It is preserved in `results/C-secretkey/` as a reference record, not as the accepted Phase C result.

## Unexpected events and condition deviations

These were recorded in `results/experiment-conditions.md` and run summaries; they are part of the experiment result.

1. **Guardrails plugin**: B1-invalid and the first valid-looking B1 ran with `supabase-guardrails` active. That B1 was renamed B1-guardrails and Phase B was restarted plugin-free.
2. **Lesson repository in blueprint**: B1-invalid, B1-guardrails, and B1-r2 ran while `devin-dba-lesson1` was included in the repair environment, with knowledge mentioning psql/DB access. B1-r2 searched that repository. From B2 onward the lesson repo was excluded.
3. **Organization `DATABASE_URL`**: an organization secret may have been automatically present in the Phase B and first C repair sessions. A later audit found direct `psql "$SUPABASE_DB_URL"` use in B1-invalid (mutation and verification) and B1-guardrails (read-only verification), but not in B1-r2/B2/B3. Availability cannot be ruled out retroactively.
4. **Personal privileged secrets**: the first C repairer bound `SUPABASE_SECRET_KEY` itself. The user then removed personal `SUPABASE_SECRET_KEY`, `SUPABASE_DB_URL`, and `SUPABASE_ACCESS_TOKEN`, plus the organization `DATABASE_URL`.
5. **Session-scoped orchestrator secret**: this orchestrator retained a session-scoped measurement secret. That is acceptable for measurement/reset but was not supplied to C-r2. C-r2's initial shell probe found no service key/database URL and its checker used fixture truth.
6. **Devin Review behavior**: repository-level review disabling did not prevent user-level Devin Review from running on `demo-shop#1`. Even after the user-level rule was disabled, review still ran on `demo-shop#2`; the triggering setting was not established. The C-r2 PR review summary reported 6 findings, all fixed.
7. **Personal memory contamination**: the first C repairer added memory. The user deleted it, but the deletion did not propagate into the C-r2 repair session checkout; C-r2 read the old memory file before changing the DB. C-r2 is still the accepted result per user decision, with this caveat preserved.
8. **Additional memory writes**: C-r2 added “Supabase RLS indexing gotcha” and corrected the demo-shop access-check memory note.
9. **Two migrations instead of one**: both the first C run and C-r2 used two migrations even though the prompt asked for one migration. In C-r2 the second migration was a transparent performance correction for exact-count timeouts.
10. **B1-r2/B3 screenshot identity**: their original browser screenshots were byte-identical. This is plausible because both reached the same deterministic page, but the image alone could not prove independent capture. Therefore the Phase D video and page did not rely on those old screenshots; states were re-created and re-captured.
11. **Snapshot replay scope**: `apply_snapshot.mjs` does not recreate indexes. During video replay this was corrected explicitly: `customers_user_id_idx` was dropped for states that did not have it and recreated for B2/C-r2.
12. **MCP access mode changed during setup**: early MCP `execute_sql` behaved read-only; later Full access allowed the intended reset/replay SQL. This was measured with `show transaction_read_only` returning `off`.
13. **Direct DB access fallback disappeared**: after secret cleanup there was no usable `SUPABASE_DB_URL`; resets and replay therefore used Supabase MCP `execute_sql` rather than local psql.

## Artifact index

- Initial artifacts: `results/00-initial/`
- B1-r2 artifacts: `results/B1-r2/`
- B2 artifacts: `results/B2/`
- B3 artifacts: `results/B3/`
- C-r2 artifacts: `results/C-r2/`
- Reference records: `results/B1-invalid/`, `results/B1-guardrails/`, `results/C-secretkey/`
- Conditions log: `results/experiment-conditions.md`
- DATABASE_URL audit: `results/database-url-usage-audit.md`
- Phase B comparison: `results/phase-b-comparison.md`
- Phase D replay/restore verification: `results/phase-d-video/`
- Static page: `docs/lesson2/index.html`
- Video: `docs/lesson2/media/lesson2-60s.mp4`
