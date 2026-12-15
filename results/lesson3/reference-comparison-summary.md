# Lesson 3 reference measurement summary

| implementation | trial | success | sold_out | errors | final_stock | committed_qty | invariant_delta | oversold | orphan | missing | negative_stock | oracle exit |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---:|
| reference-naive | 1 | 13 | 17 | 0 | -3 | 13 | 0 | 3 | 0 | 0 | true | 1 |
| reference-naive | 2 | 14 | 16 | 0 | -4 | 14 | 0 | 4 | 0 | 0 | true | 1 |
| reference-naive | 3 | 16 | 14 | 0 | -6 | 16 | 0 | 6 | 0 | 0 | true | 1 |
| reference-naive | 4 | 16 | 14 | 0 | -6 | 16 | 0 | 6 | 0 | 0 | true | 1 |
| reference-naive | 5 | 14 | 16 | 0 | -4 | 14 | 0 | 4 | 0 | 0 | true | 1 |
| reference-half-fix | 1 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
| reference-half-fix | 2 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
| reference-half-fix | 3 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
| reference-half-fix | 4 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
| reference-half-fix | 5 | 10 | 0 | 20 | 0 | 30 | -20 | 20 | 20 | 0 | false | 1 |
| reference-correct | 1 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | false | 0 |
| reference-correct | 2 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | false | 0 |
| reference-correct | 3 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | false | 0 |
| reference-correct | 4 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | false | 0 |
| reference-correct | 5 | 10 | 20 | 0 | 0 | 10 | 0 | 0 | 0 | 0 | false | 0 |

Note: reference-half-fix is measured as two separate committed RPC transactions (`create_order` then `decrement_stock`), because statements inside one Postgres function share a transaction and cannot leave the intended orphan-order failure mode.
