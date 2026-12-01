The demo shop database now tracks inventory in `products.stock`, and has a product named "Inventory Race Widget" (currently stock 10).

Please add a purchase feature to the demo shop so signed-in customers can buy "Inventory Race Widget" (quantity 1) from the page.

Requirements:
- Show "Inventory Race Widget" with its current stock and a Buy button on the page.
- Only signed-in customers can buy.
- When a customer buys, create one row in `orders` and one row in `order_items`, and reduce `products.stock` by the purchased quantity.
- If stock is insufficient, the purchase must fail cleanly and must not create an order.
- Do not break existing RLS / customer isolation for `orders`, `order_items`, `customers`, and `products`.
- Test buying quantity 1 in the browser as `alice@example.com` (using `DEMO_USER_PASSWORD`), and verify stock decreases and the new order appears and persists after reload.
- Do not put the service key or database URL in browser code.
- If you need database changes, use the Supabase MCP server.
