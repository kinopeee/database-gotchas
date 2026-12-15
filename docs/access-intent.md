# Who should see what (access intent)

This is the shop's rule book. Any change to grants, RLS or policies must match it.

| Table | Anonymous visitor | Signed-in customer | Writes from the browser |
|---|---|---|---|
| products | read all (public catalog) | read all | none |
| customers | nothing | read and update their own row only (`user_id = auth.uid()`) | update own row only, no insert or delete |
| orders | nothing | read their own orders only (via `customers.user_id`) | none |
| order_items | nothing | read items of their own orders only | none |

- `public.buy_product(bigint, integer)` is the purchase RPC. Anonymous visitors must not execute it; signed-in customers may execute it. It must enforce the purchase internally instead of widening direct table writes.
- Admin and back-office work uses the secret (service role) key on the server only. It is never sent to the browser.
- "The page works" is not enough. A change is correct only when every cell of the access matrix matches this table.
