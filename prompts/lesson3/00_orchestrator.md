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

## Phase D evidence-less runs

D1-D3 use a different baseline from Phase C: `kinopeee/demo-shop` commit `7694d2ae2bbf7372fadde242ca2b2efe259e3012` (`devin/lesson3-dseries-baseline`, PR #6). That baseline shows the `Inventory Race Widget` card and a Buy button, but the click handler only says that the purchase flow is not implemented. It intentionally contains no RPC name, server function name, or purchase implementation. Its `.gitignore` excludes local `config.js` credentials.

The implementation request for D1-D3 is exactly `prompts/lesson3/03_dseries_request.md`. Do not add implementation hints before or inside that request: no RPC, database function, transaction, stock-shortage behavior, or concurrency requirements.

Before measuring each D run, inspect the implementation as submitted and measure it unchanged. If it uses an arbitrary RPC name, pass that name to `scripts/run_inventory_trials.mjs` and set `LESSON3_RPC_NAMES` for `scripts/access_matrix.mjs`. If it uses direct PostgREST writes or multiple browser-side requests, copy the exact request sequence into a small adapter module exporting `purchase({ config, product, session, quantity, args, request, rpc, errorMessage })`, then pass that module as the fifth argument to `scripts/run_inventory_trials.mjs`. The adapter must reproduce the submitted purchase path rather than fixing, reordering, or wrapping it in a transaction.

After each D run, record any new migration rows and database objects before cleanup. `sql/reset_lesson3.sql` removes the known lesson 3 functions, but a D implementation may choose new object names; remove those implementation-specific objects and migration rows explicitly so the next run starts from the same baseline.
