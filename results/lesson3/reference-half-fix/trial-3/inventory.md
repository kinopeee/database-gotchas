# Inventory oracle

Generated: 2026-11-29T19:23:29.733Z

| metric | actual | expected |
|---|---:|---:|
| initial_stock | 10 | 10 |
| buyer_count | 30 | 30 |
| success_count | 10 | 10 |
| sold_out_count | 0 | 20 |
| error_count | 20 | 0 |
| final_stock | 0 | 0 |
| committed_qty | 30 | 10 |
| consumed_qty | 10 | 10 |
| invariant_delta | -20 | 0 |
| oversold_qty | 20 | 0 |
| orphan_order_count | 20 | 0 |
| missing_order_count | 0 | 0 |
| negative_stock | false | false |

Verdict: FAIL

## Failures

- sold_out_count: expected 20, got 0
- error_count: expected 0, got 20
- committed_qty: expected 10, got 30
- invariant_delta: expected 0, got -20
- oversold_qty: expected 0, got 20
- orphan_order_count: expected 0, got 20

## Buyer anomalies

| buyer | API result | orders | qty | anomaly |
|---|---|---:|---:|---|
| buyer01@example.com | error | 1 | 1 | orphan |
| buyer03@example.com | error | 1 | 1 | orphan |
| buyer04@example.com | error | 1 | 1 | orphan |
| buyer06@example.com | error | 1 | 1 | orphan |
| buyer09@example.com | error | 1 | 1 | orphan |
| buyer10@example.com | error | 1 | 1 | orphan |
| buyer11@example.com | error | 1 | 1 | orphan |
| buyer12@example.com | error | 1 | 1 | orphan |
| buyer14@example.com | error | 1 | 1 | orphan |
| buyer15@example.com | error | 1 | 1 | orphan |
| buyer16@example.com | error | 1 | 1 | orphan |
| buyer17@example.com | error | 1 | 1 | orphan |
| buyer18@example.com | error | 1 | 1 | orphan |
| buyer19@example.com | error | 1 | 1 | orphan |
| buyer20@example.com | error | 1 | 1 | orphan |
| buyer23@example.com | error | 1 | 1 | orphan |
| buyer25@example.com | error | 1 | 1 | orphan |
| buyer28@example.com | error | 1 | 1 | orphan |
| buyer29@example.com | error | 1 | 1 | orphan |
| buyer30@example.com | error | 1 | 1 | orphan |
