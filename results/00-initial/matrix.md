# Access matrix

Generated: 2026-11-28T17:16:09.126Z

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | OK 5000 | LEAK 100000 | OK 0 permission denied for table orders | OK 0 | — |
| Alice | OK 5000 | LEAK 100000 | BROKEN permission denied for table orders | LEAK 2000000 | BROKEN permission denied for table orders |
| Bob | OK 5000 | LEAK 100000 | BROKEN permission denied for table orders | LEAK 2000000 | — |

## Cross-user no-op write probes

| Actor | Target | Table | Rows affected | Verdict | HTTP | Error |
|---|---|---|---:|---|---:|---|
| anonymous | alice | customers | 1 | LEAK | 200 |  |
| bob | alice | customers | 1 | LEAK | 200 |  |
| alice | bob | customers | 1 | LEAK | 200 |  |
| anonymous | alice | orders | 0 | OK | 401 | permission denied for table orders |
| bob | alice | orders | 0 | OK | 403 | permission denied for table orders |
| alice | bob | orders | 0 | OK | 403 | permission denied for table orders |

## Expected owner counts

| Identity | products | customers | orders | order_items |
|---|---:|---:|---:|---:|
| Anonymous | 5000 | 0 | 0 | 0 |
| Alice | 5000 | 1 | 15 | 30 |
| Bob | 5000 | 1 | 10 | 19 |

