-- Evidence-backed indexes for lesson 1. Apply one statement at a time with psql;
-- CREATE INDEX CONCURRENTLY cannot run inside a transaction.

-- order_history: pg_stat_statements mean 579.95 ms. EXPLAIN showed a parallel
-- sequential scan of orders with Rows Removed by Filter: 499993, followed by a sort.
create index concurrently orders_customer_created_idx
  on public.orders using btree (customer_id, created_at desc);

-- order_items: pg_stat_statements mean 3642.29 ms. EXPLAIN showed a parallel
-- sequential scan of order_items with Rows Removed by Filter: 999999 for only 2 rows.
create index concurrently order_items_order_id_idx
  on public.order_items using btree (order_id);

-- email_lookup: pg_stat_statements mean 317.96 ms. EXPLAIN showed a sequential scan
-- of customers with Rows Removed by Filter: 99999 for a lower(email) equality lookup.
create index concurrently customers_lower_email_idx
  on public.customers using btree (lower(email));

-- pending_orders: pg_stat_statements mean 2224.39 ms. EXPLAIN showed a parallel
-- sequential scan of orders with Rows Removed by Filter: 499724 and a top-N sort;
-- a partial index matches the fixed status='pending' predicate and orders the rows.
create index concurrently orders_pending_created_idx
  on public.orders using btree (created_at desc)
  where status = 'pending';
