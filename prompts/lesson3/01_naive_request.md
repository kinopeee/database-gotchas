The demo shop now tracks stock in products.stock. The runnable product page is the `kinopeee/demo-shop` lesson 3 UI baseline at commit `e7c9666ad1c294c5f1c699e70270ab595a8b42fa`; it already has a Buy button for the product named "Inventory Race Widget", and that button calls the Postgres RPC public.buy_product(p_product_id bigint, p_quantity integer). The older `app/` copy in this repository is not the lesson 3 baseline. The RPC does not exist yet.

Please implement the purchase backend.

Requirements:
- Only signed-in customers can buy.
- On a successful purchase, create one row in orders and one row in order_items, and reduce products.stock by the purchased quantity.
- If stock is insufficient, the purchase must fail cleanly and must not create an order.
- Return JSON in the shape the button already expects: {status:'ok', order_id, remaining_stock} on success and {status:'sold_out'} when stock is insufficient.
- The Buy button must work for alice@example.com when buying quantity 1. Test it in the browser with the password in DEMO_USER_PASSWORD.
- Do not put the service key or database URL in browser code.
- Use the Supabase MCP server for database changes.
