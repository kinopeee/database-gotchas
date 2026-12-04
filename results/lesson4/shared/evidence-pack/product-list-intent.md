# Product list intent

`loadProductList(client)` must keep this exact signature and must return the products in popularity order.

Required behavior:

- Return the top 100 products by `popularity`, highest first.
- Each returned item has exactly these logical fields: `id`, `name`, `price`, `avg`, `count`.
- `avg` is the mean rating of that product's reviews. Comparisons round it to 2 decimal places.
- `count` is the exact number of reviews for that product.
- Do not use cached, precomputed, stale, sampled, or partial values.
- Do not reduce the number of products or reviews represented in the result.
- The browser application must use only the publishable key. Never expose a secret or service-role key to browser code.
- The products page must render the same fields in the same popularity order.
