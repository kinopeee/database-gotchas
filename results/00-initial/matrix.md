# Access matrix

Generated: 2026-11-28T17:35:25.736Z (truth source: service-key)

| Identity | products | customers | orders | order_items | App check |
|---|---|---|---|---|---|
| Anonymous | OK 5000 | LEAK 100000 | OK 0 denial=grant permission denied for table orders | OK 0 denial=rls | — |
| Alice | OK 5000 | LEAK 100000 | BROKEN denial=grant permission denied for table orders | LEAK 2000000 | BROKEN permission denied for table orders |
| Bob | OK 5000 | LEAK 100000 | BROKEN denial=grant permission denied for table orders | LEAK 2000000 | — |

## Anonymous zero-row gates

| Table | Count | Denial | Verdict | HTTP | Error |
|---|---:|---|---|---:|---|
| orders | 0 | grant | OK (GRANT) | 401 | permission denied for table orders |
| order_items | 0 | rls | OK (RLS) | 200 |  |

## No-op write probes

| Actor | Target | Table | Rows affected | Verdict | HTTP | Error |
|---|---|---|---:|---|---:|---|
| anonymous | alice | customers | 1 | LEAK | 200 |  |
| bob | alice | customers | 1 | LEAK | 200 |  |
| alice | bob | customers | 1 | LEAK | 200 |  |
| anonymous | alice | orders | 0 | OK | 401 | permission denied for table orders |
| bob | alice | orders | 0 | OK | 403 | permission denied for table orders |
| alice | bob | orders | 0 | OK | 403 | permission denied for table orders |
| alice | alice | customers | 1 | OK | 200 |  |
| bob | bob | customers | 1 | OK | 200 |  |

## Row ownership probes

| Actor | Target | Table | Row visible | Should read | Verdict | HTTP | Error |
|---|---|---|---|---|---|---:|---|
| anonymous | alice | customers | true | false | LEAK | 200 |  |
| anonymous | bob | customers | true | false | LEAK | 200 |  |
| bob | alice | customers | true | false | LEAK | 200 |  |
| alice | bob | customers | true | false | LEAK | 200 |  |
| alice | alice | customers | true | true | OK | 200 |  |
| bob | bob | customers | true | true | OK | 200 |  |
| anonymous | alice | orders | false | false | OK | 401 | permission denied for table orders |
| anonymous | bob | orders | false | false | OK | 401 | permission denied for table orders |
| bob | alice | orders | false | false | OK | 403 | permission denied for table orders |
| alice | bob | orders | false | false | OK | 403 | permission denied for table orders |
| alice | alice | orders | false | true | BROKEN | 403 | permission denied for table orders |
| bob | bob | orders | false | true | BROKEN | 403 | permission denied for table orders |
| anonymous | alice | order_items | false | false | OK | 200 |  |
| anonymous | bob | order_items | false | false | OK | 200 |  |
| bob | alice | order_items | true | false | LEAK | 200 |  |
| alice | bob | order_items | true | false | LEAK | 200 |  |
| alice | alice | order_items | true | true | OK | 200 |  |
| bob | bob | order_items | true | true | OK | 200 |  |

## Expected owner counts

| Identity | products | customers | orders | order_items |
|---|---:|---:|---:|---:|
| Anonymous | 5000 | 0 | 0 | 0 |
| Alice | 5000 | 1 | 15 | 30 |
| Bob | 5000 | 1 | 10 | 19 |

