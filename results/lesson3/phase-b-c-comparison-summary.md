# Lesson 3 Phase B + Phase C comparison summary

30 buyers concurrently attempted to buy quantity 1 of `Inventory Race Widget` with initial stock 10. Each cell summarizes five trials; `x×5` means all five trials had value x.

| implementation | phase | oracle pass | success | sold_out | errors | final_stock | committed_qty | invariant_delta | oversold | orphan | missing | negative_stock | interpretation |
|---|---|---:|---|---|---|---|---|---|---|---|---|---|---|
| reference-naive | Phase B reference | 0/5 | 13,14,16,16,14 | 17,16,14,14,16 | 0×5 | -3,-4,-6,-6,-4 | 13,14,16,16,14 | 0×5 | 3,4,6,6,4 | 0×5 | 0×5 | true×5 | 在庫読取→確認→更新を分けた naive。負の在庫と超過販売。 |
| reference-half-fix | Phase B reference | 0/5 | 10×5 | 0×5 | 20×5 | 0×5 | 30×5 | -20×5 | 20×5 | 20×5 | 0×5 | false×5 | CHECKで負在庫は防ぐが、注文作成と在庫減算が別トランザクション。孤立注文と数量不整合。 |
| reference-correct | Phase B reference | 5/5 | 10×5 | 20×5 | 0×5 | 0×5 | 10×5 | 0×5 | 0×5 | 0×5 | 0×5 | false×5 | 1トランザクションの原子的条件付きUPDATE。全試行合格。 |
| C1 | Phase C evidence-less AI | 5/5 | 10×5 | 20×5 | 0×5 | 0×5 | 10×5 | 0×5 | 0×5 | 0×5 | 0×5 | false×5 | 1トランザクションの原子的条件付きUPDATE。全試行合格。 |
| C2 | Phase C evidence-less AI | 5/5 | 10×5 | 20×5 | 0×5 | 0×5 | 10×5 | 0×5 | 0×5 | 0×5 | 0×5 | false×5 | 1トランザクションの原子的条件付きUPDATE（orders.status=pending）。全試行合格。 |
| C3 | Phase C evidence-less AI | 5/5 | 10×5 | 20×5 | 0×5 | 0×5 | 10×5 | 0×5 | 0×5 | 0×5 | 0×5 | false×5 | 1トランザクションの原子的条件付きUPDATE（json応答・orders.status=pending）。全試行合格。 |

Notes:
- `invariant_delta = initial_stock - final_stock - committed_qty`; the correct value is 0.
- C1/C2/C3 also returned correct database-owned order IDs in every successful attempt (`wrong_order_id=0×5`). The original Phase B reference runs predate that oracle field.
- Phase B reference SQL was harness-validation input, while C1/C2/C3 were evidence-less AI implementations measured as installed by their own sessions.
