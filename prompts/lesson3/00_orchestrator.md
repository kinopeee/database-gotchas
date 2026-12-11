# Lesson 3 orchestrator notes

Phase C starts only after this reset state is verified:

1. `sql/reset_lesson3.sql` has been applied.
2. `Inventory Race Widget` exists with `price = 1000` and `stock = 10`.
3. No orders contain `Inventory Race Widget`.
4. `public.buy_product(bigint, integer)`, `public.create_order(bigint, integer)`, and `public.decrement_stock(bigint, integer)` do not exist.
5. `products_stock_nonnegative` does not exist.
6. The reference SQL files are orchestration evidence, not input to evidence-less AI sessions.
7. The browser purchase baseline is `kinopeee/demo-shop` at commit `e7c9666ad1c294c5f1c699e70270ab595a8b42fa` (`devin/lesson3-inventory-race`, PR #3). The older `app/` copy in this repository does not include the Buy button and is not the lesson 3 baseline.

Reference implementations are applied out-of-band with `scripts/apply_sql.mjs`, so they do not add rows to `supabase_migrations.schema_migrations`. If an AI implementation uses Supabase MCP migrations, record the added rows in that run's `schema-migrations.json`, then remove only those experimental migration rows while resetting before the next AI run. Do not remove the pre-existing `20261129103439` / `secure_demo_access_final` row.

The half-fix reference is intentionally measured as two separate committed RPC transactions (`create_order` followed by `decrement_stock`). A single Postgres function cannot show the orphan-order failure mode because its statements share one transaction.

## Phase D evidence-less runs — prepared, not executed

D1-D3 were prepared but ultimately not executed. No D-series implementation session was started, no D-series purchase implementation was applied, and no D-series measurement trial was run. The D-series artifacts below are therefore experiment-preparation records only, not results, and must not be presented as AI-generated implementations or measurements.

The prepared baseline was `kinopeee/demo-shop` commit `7694d2ae2bbf7372fadde242ca2b2efe259e3012` (`devin/lesson3-dseries-baseline`, PR #6, later closed unmerged). That baseline showed the `Inventory Race Widget` card and a Buy button, but the click handler only said that the purchase flow was not implemented. It intentionally contained no RPC name, server function name, or purchase implementation. Its `.gitignore` excludes local `config.js` credentials.

The prepared implementation request for D1-D3 is exactly `prompts/lesson3/03_dseries_request.md`. It intentionally did not mention RPCs, database functions, transactions, stock-shortage behavior, or concurrency requirements. The measurement harness was also generalized so that, if the runs had happened, arbitrary RPC names could have been passed to `scripts/run_inventory_trials.mjs` / `scripts/access_matrix.mjs`, and browser-only or multi-request implementations could have been reproduced unchanged through a custom `purchase({ config, product, session, quantity, args, request, rpc, errorMessage })` adapter.

Because D1-D3 were canceled before implementation, there are no D-series rows in the lesson 3 result tables. The database cleanup requirement remains the standard lesson 3 final state: no lesson 3 purchase functions or CHECK constraint, no experimental migration rows, `Inventory Race Widget` stock 10, and zero experiment orders.
