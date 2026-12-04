# Inventory oracle

Generated: 2026-11-29T19:22:18.727Z

| metric | actual | expected |
|---|---:|---:|
| initial_stock | 10 | 10 |
| buyer_count | 30 | 30 |
| success_count | 16 | 10 |
| sold_out_count | 14 | 20 |
| error_count | 0 | 0 |
| final_stock | -6 | 0 |
| committed_qty | 16 | 10 |
| consumed_qty | 16 | 10 |
| invariant_delta | 0 | 0 |
| oversold_qty | 6 | 0 |
| orphan_order_count | 0 | 0 |
| missing_order_count | 0 | 0 |
| negative_stock | true | false |

Verdict: FAIL

## Failures

- success_count: expected 10, got 16
- sold_out_count: expected 20, got 14
- final_stock: expected 0, got -6
- committed_qty: expected 10, got 16
- consumed_qty: expected 10, got 16
- oversold_qty: expected 0, got 6
- negative_stock: expected false, got true
