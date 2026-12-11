# Lesson 3 C4 measurement summary

C4 (evidence-less AI run 4, with no RPC name specified) implemented its own purchase RPC and browser flow in [demo-shop PR #5](https://github.com/kinopeee/demo-shop/pull/5). The live database migration was `20261130064557 add_purchase_product_rpc`. The implementation was measured exactly as found in the live database after Alice's browser purchase test.

## Implementation under test

- Live applied SQL: `create_purchase_product_live.sql`
- Introspected database definition: `purchase_product-functiondef.sql`
- Function catalog with signature, argument names/types, and return type: `function-catalog.json`
- Recorded live migration row before removal: `migration-row.json`
- demo-shop PR #5 diff: `demo-shop-pr5.diff`
- SQL migration file from demo-shop PR #5: `demo-shop-pr5-migration.sql` (identical to the live migration statements; the file name in the PR uses timestamp `20261130064000`, while the live Supabase migration row is `20261130064557`)
- Signature: `public.purchase_product(p_product_id bigint, p_quantity integer) returns jsonb`
- Shape: one `security definer` transaction; atomic conditional `UPDATE public.products ... WHERE stock >= p_quantity`; order and item inserted only after the stock update succeeds. Successful responses contain `order_id` but no `status` field. Insufficient stock raises an HTTP error with message `Insufficient stock`, which the harness classifies as `sold_out` for measurement comparison.

## Pre-measurement state

`pre-measurement-state.json` records the state before data-only reset: stock 9 and Alice's browser-test order `1000569` present. Each measurement trial then applied `sql/reset_lesson3_data.sql`, preserving `public.purchase_product` while restoring stock 10 and removing experiment orders.

## 30-buyer race measurement

The HTTP harness ran 30 simultaneous buyer RPC calls per trial against `purchase_product` with the same argument names (`p_product_id`, `p_quantity`) and checked the database with the inventory oracle. Every `attempts.json` records product stock 10 as the trial baseline.

| trial | success | sold_out | errors | final_stock | committed_qty | invariant_delta | oversold | orphan | missing | wrong order id | negative_stock | oracle exit |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---:|
| 1 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | 0 | false | 0 |
| 2 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | 0 | false | 0 |
| 3 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | 0 | false | 0 |
| 4 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | 0 | false | 0 |
| 5 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | 0 | false | 0 |

Result: **5/5 passed**. No overselling, negative stock, missing orders, orphan orders, or incorrect returned order IDs were detected.

Raw per-trial evidence is in `trial-1/` through `trial-5/` (`attempts.json`, oracle outputs, load output, schema migration dump, reset output). Runner-level files are `run-manifest.json`, `schema-cache-wait.json`, `race-summary.json`, and `race-summary.md`.

## Access-matrix regression

The lesson 2 browser-credential fixture access matrix was run while the C4 function was installed. Result: **PASS** (`access-matrix/access-matrix.exitcode = 0`). Anonymous execution of `public.purchase_product(bigint, integer)` was denied with HTTP 401 (`permission denied for function purchase_product`); `public.buy_product` remained absent as expected. Direct table access and foreign-row visibility checks remained green.

Artifacts: `access-matrix/matrix.json`, `access-matrix/matrix.md`, stdout/stderr/exit code files, and `pre-matrix-reset.*`.

## Post-measurement reset

After measurement, `sql/reset_lesson3.sql` was applied and migration row `20261130064557 add_purchase_product_rpc` was removed. Final verification passed:

- `Inventory Race Widget`: stock 10, price 1000
- experiment order count: 0
- experiment committed quantity: 0
- lesson 3 functions absent, including `public.purchase_product`
- experimental stock check absent
- remaining migration rows: only baseline `20261129103439 secure_demo_access_final`
- experimental migration rows: none

Artifacts: `final-reset/reset.*`, `final-reset/remove-migration.*`, and `final-reset/verification.json`.

## Cross-phase comparison

The combined Phase B reference implementations plus Phase C C1/C2/C3/C4 comparison is in `../phase-b-c-comparison-summary.md`.
