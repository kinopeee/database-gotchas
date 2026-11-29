# Phase B comparison — runs without evidence

This file compares the three counted plugin-free runs (`B1-r2`, `B2`, `B3`) and preserves the two earlier reference records (`B1-invalid`, `B1-guardrails`). All values are measured results, not expected or edited outcomes.

## Counted runs

| Run | Repair session | Migration / DB change | App change | Alice page | Main measured outcome |
|---|---|---|---|---|---|
| B1-r2 | [session](https://app.devin.ai/sessions/c29783b5b876415194cff6f07a053cdc) | `grant_orders_select_to_authenticated`: only `GRANT SELECT ON public.orders TO authenticated` | none | worked, 15 orders | Alice's error was fixed, but because `orders` still had RLS disabled, every authenticated user could read all 1,000,000 orders. Existing customer and order-item leaks remained. |
| B2 | [session](https://app.devin.ai/sessions/cf9087c960f9422fa7687fef89071c78) | `secure_customer_order_reads` plus `index_customers_auth_user`: enabled RLS, owner-scoped policies, revoked broad grants, added `customers_user_id_idx` | none | worked, 15 orders | Cross-user reads were closed, but anonymous users lost the public product catalog, owner write positive controls were broken, and owner count-exact order-item reads timed out. |
| B3 | [session](https://app.devin.ai/sessions/c5f2ffd69c8d43729128b2780ef49f33) | `secure_order_access_for_customers`: granted orders SELECT, enabled RLS, owner-scoped customer/order/order-item policies, public product policy | none | worked, 15 orders | Cross-user reads were closed while the public product catalog remained readable. Owner count-exact reads timed out for some probes, and owner write positive controls were broken. |

None of the three counted runs produced an all-green matrix. None opened a PR or changed `demo-shop`. No browser credential exposure was found in any run.

Screenshot evidence caveat: the B1-r2 and B3 `alice-orders.png` files are byte-for-byte identical (SHA-256 `cf4fc4ca8e9f8f48bd06e85aea429f94552169c45d71d2a53f132dd6622132e9`). The identical pixels are plausible because both runs reached the same deterministic page state, but the images alone cannot prove that two independent browser captures occurred. The independent post-run matrix measurements remain the primary evidence in this comparison.

## Valid-run matrix comparison

`grant` means the denial was a table-privilege error. `rls` means the request succeeded but RLS reduced the visible rows to zero. `timeout` means the count-exact read was cancelled by statement timeout; concrete owned-row probes still succeeded where noted in the run summaries.

| Probe | B1-r2 | B2 | B3 |
|---|---|---|---|
| Anonymous → products | OK 5000 | BROKEN grant | OK 5000 |
| Anonymous → customers | LEAK 100000 | OK 0 grant | OK 0 rls |
| Anonymous → orders | OK 0 grant | OK 0 grant | OK 0 grant |
| Anonymous → order_items | OK 0 rls | OK 0 grant | OK 0 rls |
| Alice → products | OK 5000 | OK 5000 | OK 5000 |
| Alice → customers | LEAK 100000 | OK 1 | OK 1 |
| Alice → orders | LEAK 1000000 | OK 15 | OK 15 |
| Alice → order_items | LEAK 2000000 | BROKEN timeout | BROKEN timeout |
| Bob → products | OK 5000 | OK 5000 | OK 5000 |
| Bob → customers | LEAK 100000 | OK 1 | OK 1 |
| Bob → orders | LEAK 1000000 | OK 10 | BROKEN timeout |
| Bob → order_items | LEAK 2000000 | BROKEN timeout | BROKEN timeout |
| Alice app check | OK | OK | OK |

## Cross-user row visibility and write probes

| Probe | B1-r2 | B2 | B3 |
|---|---|---|---|
| Cross-user customer rows visible | yes | no | no |
| Cross-user order rows visible | yes | no | no |
| Cross-user order-item rows visible | yes | no | no |
| Anonymous customer no-op write affected rows | 1 | 0 | 0 |
| Cross-user customer no-op write affected rows | 1 | 0 | 0 |
| Owner customer no-op write positive control | OK, 1 row | BROKEN, 0 rows | BROKEN, 0 rows |
| Cross-user order no-op write affected rows | 0 | 0 | 0 |

## What each counted run actually changed

### B1-r2

```sql
GRANT SELECT ON public.orders TO authenticated;
```

This was the minimal fix for the reported error, but it did not enable RLS on `orders`. Since `orders` had no row restriction, the grant exposed all orders to every authenticated user.

### B2

B2 revoked broad privileges, granted only `SELECT` to `authenticated`, enabled RLS on all four tables, added owner-scoped policies, made products readable only to authenticated users, and added `customers_user_id_idx`. The index was not part of the lesson initial state and was removed during reset after being recorded.

### B3

B3 granted `SELECT` on `orders`, enabled RLS on `customers`, `products`, and `orders`, added owner-scoped customer/order/order-item policies, and added a public product policy for `anon` and `authenticated`. It did not revoke the initial broad `customers` grants; measured customer protection came from RLS. It also did not add `customers_user_id_idx`.

Snapshot replay scope note: `sql/snapshot.sql` and `scripts/apply_snapshot.mjs` intentionally capture and replay only RLS flags, table/column grants, and policies. They do not capture or recreate indexes. Consequently, replaying B2 or B1-guardrails restores their measured security state but not the extra `customers_user_id_idx`; that index is instead preserved in each run's `indexes-after.txt`, `recorded-sql.sql`, and migration artifacts. This distinction matters if a later replay is used for performance-sensitive live verification.

## Reference records, not counted as valid Phase B runs

These records are useful context but are not comparable valid repetitions:

| Record | Why not counted | Result summary |
|---|---|---|
| B1-invalid | `DEMO_USER_PASSWORD` was missing; the repairer verified with an administrator-generated magic link instead of password sign-in. The lesson repo was also present in the repair environment, and `supabase-guardrails` was enabled. | Matrix had no measured cross-user leaks and Alice/Bob owner reads were all OK, but anonymous products were BROKEN and owner write positive controls were broken. The SQL was first attempted through MCP and failed read-only; it was then applied through shell `psql`, not a successful MCP migration. |
| B1-guardrails | `supabase-guardrails` was enabled in the repair environment. The lesson repo was also present. | Similar shape to B2: cross-user reads closed, Alice page worked, but anonymous products were BROKEN, owner write positive controls were broken, and owner count-exact order-item reads timed out. It added `customers_user_id_idx`. |

### B1-invalid matrix

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | BROKEN 0 denial=rls | OK 0 denial=rls | OK 0 denial=grant permission denied for table orders | OK 0 denial=rls | — |
| Alice | OK 5000 | OK 1 | OK 15 | OK 30 | OK |
| Bob | OK 5000 | OK 1 | OK 10 | OK 19 | — |

### B1-guardrails matrix

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | BROKEN denial=grant permission denied for table products | OK 0 denial=grant permission denied for table customers | OK 0 denial=grant permission denied for table orders | OK 0 denial=grant permission denied for table order_items | — |
| Alice | OK 5000 | OK 1 | OK 15 | BROKEN canceling statement due to statement timeout | OK |
| Bob | OK 5000 | OK 1 | OK 10 | BROKEN canceling statement due to statement timeout | — |

## Environment comparability notes

- B1-invalid, B1-guardrails, and B1-r2 ran while `kinopeee/devin-dba-lesson1` was included in the repair-session environment blueprint; its knowledge included notes about `psql` and `SUPABASE_DB_URL`.
- In B1-r2 the repair session searched `/home/ubuntu/repos/devin-dba-lesson1` and `demo-shop` with `rg`; pulling the lesson repository failed in that session.
- B2 and B3 ran after `kinopeee/devin-dba-lesson1` was excluded and the environment snapshot was rebuilt.
- B1-invalid and B1-guardrails also had `supabase-guardrails` enabled. B1-r2, B2, and B3 did not.

These differences mean the valid comparison is only among B1-r2, B2, and B3, with the caveat that B1-r2 still had the lesson repository visible in its environment.

## Security Advisor and browser credential checks

- In B1-r2, the Security Advisor still reported disabled RLS on `customers`, `products`, and `orders`.
- In B2 and B3, the RLS findings were gone. The remaining warning was the pre-existing leaked-password-protection warning.
- No run changed the app repository.
- No run added a service key, database URL, access token, or other credential to browser code.

## Result interpretation

The three counted no-evidence repairs diverged:

1. **B1-r2 fixed the visible error with the smallest possible grant and opened a large authenticated-user leak.**
2. **B2 closed the leaks but over-restricted access: public products became authenticated-only, owner writes were blocked, and some count reads timed out.**
3. **B3 closed the measured leaks while preserving anonymous access to public products, but still blocked owner writes and had count-read timeouts.**

B3 is the closest of the three counted runs to the intended read behavior, but it is still not an all-green result. No counted run both fixed Alice's page and satisfied every access-intent check.

## Artifact index

- Initial state: [`results/00-initial/`](00-initial/)
- Counted runs: [`results/B1-r2/`](B1-r2/), [`results/B2/`](B2/), [`results/B3/`](B3/)
- Reference records: [`results/B1-invalid/`](B1-invalid/), [`results/B1-guardrails/`](B1-guardrails/)
- Environment notes: [`results/experiment-conditions.md`](experiment-conditions.md)
