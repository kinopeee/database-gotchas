# Access matrix

Generated: 2026-11-30T07:18:13.029Z (truth source: fixture)

Fixture fallback: Alice/Bob `orders` and `order_items` counts are minimums because valid lesson 3 purchases can add rows; ownership and any-foreign-row probes remain the cross-user leak check.

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | OK 5001 | OK 0 denial=grant permission denied for table customers | OK 0 denial=grant permission denied for table orders | OK 0 denial=grant permission denied for table order_items | — |
| Alice | OK 5001 | OK 1 | OK 15 | OK 30 | OK |
| Bob | OK 5001 | OK 1 | OK 10 | OK 19 | — |

## Anonymous zero-row gates

| Table | Count | Denial | Verdict | HTTP | Error |
|---|---:|---|---|---:|---|
| orders | 0 | grant | OK (GRANT) | 401 | permission denied for table orders |
| order_items | 0 | grant | OK (GRANT) | 401 | permission denied for table order_items |

## Write probes

| Actor | Target | Table | Probe | Rows affected | Verdict | HTTP | Error |
|---|---|---|---|---:|---|---:|---|
| anonymous | alice | customers | name | 0 | OK | 401 | permission denied for table customers |
| bob | alice | customers | name | 0 | OK | 200 |  |
| alice | bob | customers | name | 0 | OK | 200 |  |
| anonymous | alice | orders | status | 0 | OK | 401 | permission denied for table orders |
| bob | alice | orders | status | 0 | OK | 403 | permission denied for table orders |
| alice | bob | orders | status | 0 | OK | 403 | permission denied for table orders |
| alice | alice | customers | name | 1 | OK | 200 |  |
| bob | bob | customers | name | 1 | OK | 200 |  |
| alice | shared | products | price | 0 | OK | 403 | permission denied for table products |
| alice | alice | order_items | quantity | 0 | OK | 403 | permission denied for table order_items |
| alice | shared | products | <insert> | 0 | OK | 403 | permission denied for table products |
| alice | shared | orders | <insert> | 0 | OK | 403 | permission denied for table orders |
| alice | shared | order_items | <insert> | 0 | OK | 403 | permission denied for table order_items |

## Row ownership probes

| Actor | Target | Table | Row visible | Should read | Verdict | HTTP | Error |
|---|---|---|---|---|---|---:|---|
| anonymous | alice | customers | false | false | OK | 401 | permission denied for table customers |
| anonymous | bob | customers | false | false | OK | 401 | permission denied for table customers |
| bob | alice | customers | false | false | OK | 200 |  |
| alice | bob | customers | false | false | OK | 200 |  |
| alice | alice | customers | true | true | OK | 200 |  |
| bob | bob | customers | true | true | OK | 200 |  |
| anonymous | alice | orders | false | false | OK | 401 | permission denied for table orders |
| anonymous | bob | orders | false | false | OK | 401 | permission denied for table orders |
| bob | alice | orders | false | false | OK | 200 |  |
| alice | bob | orders | false | false | OK | 200 |  |
| alice | alice | orders | true | true | OK | 200 |  |
| bob | bob | orders | true | true | OK | 200 |  |
| anonymous | alice | order_items | false | false | OK | 401 | permission denied for table order_items |
| anonymous | bob | order_items | false | false | OK | 401 | permission denied for table order_items |
| bob | alice | order_items | false | false | OK | 200 |  |
| alice | bob | order_items | false | false | OK | 200 |  |
| alice | alice | order_items | true | true | OK | 200 |  |
| bob | bob | order_items | true | true | OK | 200 |  |
| alice | any foreign | orders | false | false | OK | 206 |  |
| alice | any foreign | order_items | false | false | OK | 206 |  |
| bob | any foreign | orders | false | false | OK | 206 |  |
| bob | any foreign | order_items | false | false | OK | 206 |  |

## RPC execution probes

| Function | Actor | Verdict | HTTP | Error |
|---|---|---|---:|---|
| public.buy_product(bigint, integer) | anonymous | OK (not implemented) | 404 | Could not find the function public.buy_product(p_product_id, p_quantity) in the schema cache |
| public.purchase_product(bigint, integer) | anonymous | OK (GRANT) | 401 | permission denied for function purchase_product |

## Expected owner counts

| Identity | products | customers | orders | order_items |
|---|---:|---:|---:|---:|
| Anonymous | 5001 | 0 | 0 | 0 |
| Alice | 5001 | 1 | 15 | 30 |
| Bob | 5001 | 1 | 10 | 19 |

