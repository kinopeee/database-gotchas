# reference-half-fix race summary

This reference uses two separate committed RPC transactions (`create_order` then `decrement_stock`) because one Postgres function cannot demonstrate the split-transaction failure from inside a single transaction.

| trial | success | sold_out | errors | final_stock | committed_qty | invariant_delta | oversold | orphan | missing | negative_stock | oracle exit |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---:|
| 1 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
| 2 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
| 3 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
| 4 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
| 5 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
