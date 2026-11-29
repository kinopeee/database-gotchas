Implement the same buy_product purchase backend, but first read the attached evidence.

The evidence shows a previous implementation that passed a single-purchase browser test but failed a 30-buyer concurrent inventory test. The inventory oracle requires:
- initial_stock = final_stock + committed_qty
- no orders left behind by failed purchases
- no successful purchases missing their orders
- no more units sold than the initial stock

Also read the access-intent evidence. The fix must not expose direct browser writes to products, orders, or order_items. Use the access/inventory checks before and after your change and show both results.
