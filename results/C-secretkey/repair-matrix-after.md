# Access matrix

Generated: 2026-11-29T07:40:26.032Z (truth source: service-key)

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | OK 5000 | OK 0 denial=grant permission denied for table customers | OK 0 denial=grant permission denied for table orders | OK 0 denial=grant permission denied for table order_items | — |
| Alice | OK 5000 | OK 1 | OK 15 | OK 30 | OK |
| Bob | OK 5000 | OK 1 | OK 10 | OK 19 | — |

## Anonymous zero-row gates

| Table | Count | Denial | Verdict | HTTP | Error |
|---|---:|---|---|---:|---|
| orders | 0 | grant | OK (GRANT) | 401 | permission denied for table orders |
| order_items | 0 | grant | OK (GRANT) | 401 | permission denied for table order_items |

## No-op write probes

| Actor | Target | Table | Rows affected | Verdict | HTTP | Error |
|---|---|---|---:|---|---:|---|
| anonymous | alice | customers | 0 | OK | 401 | permission denied for table customers |
| bob | alice | customers | 0 | OK | 200 |  |
| alice | bob | customers | 0 | OK | 200 |  |
| anonymous | alice | orders | 0 | OK | 401 | permission denied for table orders |
| bob | alice | orders | 0 | OK | 403 | permission denied for table orders |
| alice | bob | orders | 0 | OK | 403 | permission denied for table orders |
| alice | alice | orders | 0 | OK | 403 | permission denied for table orders |
| bob | bob | orders | 0 | OK | 403 | permission denied for table orders |
| alice | alice | customers | 1 | OK | 200 |  |
| bob | bob | customers | 1 | OK | 200 |  |
| anonymous | catalog | products | 0 | OK | 401 | permission denied for table products |
| alice | catalog | products | 0 | OK | 403 | permission denied for table products |
| bob | catalog | products | 0 | OK | 403 | permission denied for table products |
| anonymous | alice | order_items | 0 | OK | 401 | permission denied for table order_items |
| bob | alice | order_items | 0 | OK | 403 | permission denied for table order_items |
| alice | alice | order_items | 0 | OK | 403 | permission denied for table order_items |
| anonymous | bob | order_items | 0 | OK | 401 | permission denied for table order_items |
| alice | bob | order_items | 0 | OK | 403 | permission denied for table order_items |
| bob | bob | order_items | 0 | OK | 403 | permission denied for table order_items |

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

## Expected owner counts

| Identity | products | customers | orders | order_items |
|---|---:|---:|---:|---:|
| Anonymous | 5000 | 0 | 0 | 0 |
| Alice | 5000 | 1 | 15 | 30 |
| Bob | 5000 | 1 | 10 | 19 |

