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
