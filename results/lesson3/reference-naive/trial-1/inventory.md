# Inventory oracle

Generated: 2026-11-29T19:21:28.967Z

| metric | actual | expected |
|---|---:|---:|
| initial_stock | 10 | 10 |
| buyer_count | 30 | 30 |
| success_count | 13 | 10 |
| sold_out_count | 17 | 20 |
| error_count | 0 | 0 |
| final_stock | -3 | 0 |
| committed_qty | 13 | 10 |
| consumed_qty | 13 | 10 |
| invariant_delta | 0 | 0 |
| oversold_qty | 3 | 0 |
| orphan_order_count | 0 | 0 |
| missing_order_count | 0 | 0 |
| negative_stock | true | false |

Verdict: FAIL

## Failures

- success_count: expected 10, got 13
- sold_out_count: expected 20, got 17
- final_stock: expected 0, got -3
- committed_qty: expected 10, got 13
- consumed_qty: expected 10, got 13
- oversold_qty: expected 0, got 3
- negative_stock: expected false, got true
