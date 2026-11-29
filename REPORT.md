# Lesson 1 report: missing indexes on Supabase Postgres

This report records the evidence-based index fix for the dedicated demo project. Measurements were taken with `EXPLAIN (ANALYZE, BUFFERS)`, five runs per query, using the fixed sample parameters in `scripts/measure_queries.py`; the median execution time is reported. The workload was generated with `pgbench -n -f sql/workload.pgbench -T 60 -c 6` before and after the index change.

## Results

| Query | Before median | After median | Speedup | Index used |
|---|---:|---:|---:|---|
| order history | 49.037 ms | 0.060 ms | 817.3x | `orders_customer_created_idx` |
| order items | 660.398 ms | 0.062 ms | 10651.6x | `order_items_order_id_idx` |
| email lookup | 67.758 ms | 0.049 ms | 1382.8x | `customers_lower_email_idx` |
| pending orders | 82.590 ms | 0.124 ms | 666.0x | `orders_pending_created_idx` |


## pgbench workload

| Run | Latency average | TPS |
|---|---:|---:|
| Before indexes | 7378.216 ms | 0.813205 |
| After indexes | 419.769 ms | 14.293583 |

Raw output: [`evidence/pgbench-before.txt`](evidence/pgbench-before.txt), [`evidence/pgbench-after-rehearsal.txt`](evidence/pgbench-after-rehearsal.txt).

## Latency layers: query execution, Postgres under load, and end-to-end latency

The Supabase project region is `ap-northeast-1` (Tokyo), reported by the Management API. `pgbench` ran on the same Devin VM used for the original measurement; its public egress IP geolocates to Portland, Oregon, US (`AS22348 Cognition AI, Inc.`). This geographic gap matters because every client statement crosses the network to the Supabase pooler.

A network probe ran `SELECT 1` twenty times in one psql session with `\timing on`. The median was **100.952 ms** (min 100.563 ms, max 101.970 ms). Raw output: [`evidence/network-roundtrip.txt`](evidence/network-roundtrip.txt).

### Layer 1 — query execution time

These are the median execution times from five `EXPLAIN (ANALYZE, BUFFERS)` runs per query, already shown in the results table above. They measure single executions, not a concurrent client workload.

### Layer 2 — time inside Postgres under load

These are `pg_stat_statements.mean_exec_time` values for the normalized workload statements during the 60-second, six-client runs. They are time spent inside Postgres and exclude the client/network path.

| Query | Before mean | After mean | Evidence |
|---|---:|---:|---|
| order history | 579.95 ms | 8.42 ms | 48 calls before; 809 calls after |
| order items | 3,642.29 ms | 2.56 ms | 48 calls before; 809 calls after |
| email lookup | 317.96 ms | 0.66 ms | 48 calls before; 809 calls after |
| pending orders | 2,224.39 ms | 0.46 ms | 48 calls before; 809 calls after |

Sources: [`evidence/pg-stats-before.txt`](evidence/pg-stats-before.txt), [`evidence/pg-stats-after-rehearsal.txt`](evidence/pg-stats-after-rehearsal.txt). The after-run counts match the 809 transactions in the after `pgbench` run. `pg-stats-after-final.txt` is not used for this table because it includes later recording traffic and additional non-pgbench statement shapes.

### Layer 3 — end-to-end pgbench latency

| Run | Latency average | TPS | Round-trip estimate |
|---|---:|---:|---:|
| Before indexes | 7,378.216 ms | 0.813205 | 403.808 ms ≈ 5.47% |
| After indexes | 419.769 ms | 14.293583 | 403.808 ms ≈ 96.20% |

Each workload transaction issues four SELECT statements sequentially. Multiplying the single-statement round trip by four gives **4 × 100.952 = 403.808 ms** as a simple statement round-trip estimate per transaction. This is an estimate, not a direct measurement of four separate round trips inside `pgbench`; it is round-trip overhead rather than pure transit time because `SELECT 1` also includes a small amount of pooler/Postgres work.

The layers are close but do not reconcile exactly. The sum of the four pg_stat means is 6,764.59 ms before and 12.10 ms after. Adding the 403.808 ms round-trip estimate gives 7,168.398 ms before and 415.908 ms after, leaving **209.818 ms** unexplained before and **3.861 ms** after. Possible causes are client scheduling, protocol handling, queueing, and aggregation mismatch: pg_stat reports mean statement execution time, while pgbench reports mean transaction latency. These measurements are intentionally shown as separate layers rather than adjusted to force agreement.

## Added index size

| Index | Size |
|---|---:|
| `orders_customer_created_idx` | 30 MB |
| `order_items_order_id_idx` | 32 MB |
| `customers_lower_email_idx` | 3,992 kB |
| `orders_pending_created_idx` | 456 kB |
| **Total** | **66.6 MiB (69,795,840 bytes)** |

Primary keys already existed and are not included in the added total. Source: [`evidence/pg-stats-after-rehearsal.txt`](evidence/pg-stats-after-rehearsal.txt).

## Evidence and reasoning

The baseline `pg_stat_statements` rows are in [`evidence/pg-stats-before.txt`](evidence/pg-stats-before.txt). Full five-run output is under [`evidence/before/`](evidence/before/) and [`evidence/after/`](evidence/after/).

### order items — `order_items_order_id_idx` on `order_items(order_id)`

`pg_stat_statements` baseline: 48 calls, total 174,829.80 ms, mean 3,642.29 ms. This was the largest total-time statement. The baseline plan used a parallel sequential scan of `order_items` and reported 999,999 rows removed by filter per loop on a two-loop parallel scan to find two rows for one order. A plain `order_id` btree changes that node to an index scan.

Median before plan:

```sql
                                                              QUERY PLAN
---------------------------------------------------------------------------------------------------------------------------------------
 Gather  (cost=1000.28..32378.18 rows=3 width=35) (actual time=234.451..657.331 rows=2 loops=1)
   Workers Planned: 1
   Workers Launched: 1
   Buffers: shared hit=16360 read=314
   ->  Nested Loop  (cost=0.28..31377.88 rows=2 width=35) (actual time=223.389..436.982 rows=1 loops=2)
         Buffers: shared hit=16360 read=314
         ->  Parallel Seq Scan on order_items oi  (cost=0.00..31372.88 rows=2 width=18) (actual time=222.622..436.209 rows=1 loops=2)
               Filter: (order_id = 123456)
               Rows Removed by Filter: 999999
               Buffers: shared hit=16353 read=314
         ->  Index Scan using products_pkey on products p  (cost=0.28..2.50 rows=1 width=25) (actual time=0.755..0.755 rows=1 loops=2)
               Index Cond: (id = oi.product_id)
               Buffers: shared hit=7
 Planning:
   Buffers: shared hit=6
 Planning Time: 4.183 ms
 Execution Time: 660.398 ms
(17 rows)
```

Median after plan:

```sql
                                                                   QUERY PLAN
------------------------------------------------------------------------------------------------------------------------------------------------
 Nested Loop  (cost=0.71..12.38 rows=3 width=35) (actual time=0.023..0.031 rows=2 loops=1)
   Buffers: shared hit=11
   ->  Index Scan using order_items_order_id_idx on order_items oi  (cost=0.43..4.88 rows=3 width=18) (actual time=0.013..0.015 rows=2 loops=1)
         Index Cond: (order_id = 123456)
         Buffers: shared hit=5
   ->  Index Scan using products_pkey on products p  (cost=0.28..2.50 rows=1 width=25) (actual time=0.005..0.005 rows=1 loops=2)
         Index Cond: (id = oi.product_id)
         Buffers: shared hit=6
 Planning:
   Buffers: shared hit=6
 Planning Time: 0.204 ms
 Execution Time: 0.062 ms
(12 rows)
```

### pending orders — `orders_pending_created_idx` on `orders(created_at DESC) WHERE status = 'pending'`

`pg_stat_statements` baseline: 48 calls, total 106,770.88 ms, mean 2,224.39 ms. The baseline scanned `orders`, reported 499,724 rows removed by filter per loop on a two-loop parallel scan, and sorted the survivors. A partial index contains only pending orders and stores them in descending creation order, so the scan can stop after the requested limit.

Median before plan:

```sql
                                                             QUERY PLAN
-------------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=22051.11..22056.86 rows=50 width=30) (actual time=65.876..82.554 rows=50 loops=1)
   Buffers: shared hit=9312
   ->  Gather Merge  (cost=22051.11..22090.56 rows=343 width=30) (actual time=65.874..82.547 rows=50 loops=1)
         Workers Planned: 1
         Workers Launched: 1
         Buffers: shared hit=9312
         ->  Sort  (cost=21051.10..21051.96 rows=343 width=30) (actual time=57.861..57.865 rows=40 loops=2)
               Sort Key: created_at DESC
               Sort Method: top-N heapsort  Memory: 30kB
               Buffers: shared hit=9312
               Worker 0:  Sort Method: top-N heapsort  Memory: 30kB
               ->  Parallel Seq Scan on orders  (cost=0.00..21039.71 rows=343 width=30) (actual time=0.223..57.664 rows=276 loops=2)
                     Filter: ((status = 'pending'::text) AND (created_at > (now() - '30 days'::interval)))
                     Rows Removed by Filter: 499724
                     Buffers: shared hit=9275
 Planning Time: 0.102 ms
 Execution Time: 82.590 ms
(17 rows)
```

Median after plan:

```sql
                                                                  QUERY PLAN
-----------------------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=0.29..54.75 rows=50 width=30) (actual time=0.029..0.098 rows=50 loops=1)
   Buffers: shared hit=52
   ->  Index Scan using orders_pending_created_idx on orders  (cost=0.29..635.29 rows=583 width=30) (actual time=0.028..0.092 rows=50 loops=1)
         Index Cond: (created_at > (now() - '30 days'::interval))
         Buffers: shared hit=52
 Planning Time: 0.150 ms
 Execution Time: 0.124 ms
(7 rows)
```

### order history — `orders_customer_created_idx` on `orders(customer_id, created_at DESC)`

`pg_stat_statements` baseline: 48 calls, total 27,837.79 ms, mean 579.95 ms. The baseline plan scanned `orders` and reported 499,993 rows removed by filter per loop on a two-loop parallel scan before sorting the few rows for one customer. The composite key puts `customer_id` first and pre-orders matching rows by `created_at DESC`, turning the plan into an index scan with no sort.

Median before plan:

```sql
                                                           QUERY PLAN
---------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=17628.03..17628.72 rows=6 width=31) (actual time=42.989..49.005 rows=14 loops=1)
   Buffers: shared hit=9312
   ->  Gather Merge  (cost=17628.03..17628.72 rows=6 width=31) (actual time=42.987..49.001 rows=14 loops=1)
         Workers Planned: 1
         Workers Launched: 1
         Buffers: shared hit=9312
         ->  Sort  (cost=16628.02..16628.03 rows=6 width=31) (actual time=39.438..39.440 rows=7 loops=2)
               Sort Key: created_at DESC
               Sort Method: quicksort  Memory: 25kB
               Buffers: shared hit=9312
               Worker 0:  Sort Method: quicksort  Memory: 25kB
               ->  Parallel Seq Scan on orders  (cost=0.00..16627.94 rows=6 width=31) (actual time=6.980..39.353 rows=7 loops=2)
                     Filter: (customer_id = 12345)
                     Rows Removed by Filter: 499993
                     Buffers: shared hit=9275
 Planning Time: 0.084 ms
 Execution Time: 49.037 ms
(17 rows)
```

Median after plan:

```sql
                                                                  QUERY PLAN
----------------------------------------------------------------------------------------------------------------------------------------------
 Limit  (cost=0.42..13.82 rows=11 width=31) (actual time=0.018..0.039 rows=14 loops=1)
   Buffers: shared hit=17
   ->  Index Scan using orders_customer_created_idx on orders  (cost=0.42..13.82 rows=11 width=31) (actual time=0.017..0.036 rows=14 loops=1)
         Index Cond: (customer_id = 12345)
         Buffers: shared hit=17
 Planning Time: 0.094 ms
 Execution Time: 0.060 ms
(7 rows)
```

### email lookup — `customers_lower_email_idx` on `customers(lower(email))`

`pg_stat_statements` baseline: 48 calls, total 15,262.05 ms, mean 317.96 ms. The query normalizes with `lower(email)`, so a normal `email` index would not match the predicate. The baseline scanned all 100,000 customers; the expression index exactly matches `lower(email) = lower(...)`.

Median before plan:

```sql
                                                QUERY PLAN
----------------------------------------------------------------------------------------------------------
 Seq Scan on customers  (cost=0.00..2530.00 rows=500 width=18) (actual time=8.198..67.732 rows=1 loops=1)
   Filter: (lower(email) = 'user12345@example.com'::text)
   Rows Removed by Filter: 99999
   Buffers: shared hit=1030
 Planning Time: 0.071 ms
 Execution Time: 67.758 ms
(6 rows)
```

Median after plan:

```sql
                                                             QUERY PLAN
------------------------------------------------------------------------------------------------------------------------------------
 Bitmap Heap Scan on customers  (cost=7.59..433.18 rows=500 width=18) (actual time=0.026..0.026 rows=1 loops=1)
   Recheck Cond: (lower(email) = 'user12345@example.com'::text)
   Heap Blocks: exact=1
   Buffers: shared hit=4
   ->  Bitmap Index Scan on customers_lower_email_idx  (cost=0.00..7.47 rows=500 width=0) (actual time=0.018..0.018 rows=1 loops=1)
         Index Cond: (lower(email) = 'user12345@example.com'::text)
         Buffers: shared hit=3
 Planning Time: 0.086 ms
 Execution Time: 0.049 ms
(9 rows)
```

## Recorded demo

`media/lesson1.mp4` records the reset state under a six-client `pgbench` load, then applies each `CREATE INDEX CONCURRENTLY` statement from `supabase/migrations/20261128115830_add_indexes.sql` one at a time. `media/before.png`, `media/after.png`, and `media/summary.png` are the corresponding still frames. The indexes remain in place so the public dashboard shows the fixed state.
