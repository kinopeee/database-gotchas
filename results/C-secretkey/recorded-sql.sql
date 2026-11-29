-- Match browser-facing table access to access-intent.md.
-- The service role is unaffected and remains the only server-side administrative path.

-- products: readable by everyone, writable by nobody through the browser roles.
REVOKE ALL PRIVILEGES ON TABLE public.products FROM anon, authenticated;
GRANT SELECT ON TABLE public.products TO anon, authenticated;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public products are readable" ON public.products;
CREATE POLICY "Public products are readable"
ON public.products
FOR SELECT
TO anon, authenticated
USING (true);

-- customers: signed-in customers can read and update only their own row.
REVOKE ALL PRIVILEGES ON TABLE public.customers FROM anon, authenticated;
GRANT SELECT, UPDATE ON TABLE public.customers TO authenticated;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Customers can read their own row" ON public.customers;
DROP POLICY IF EXISTS "Customers can update their own row" ON public.customers;
CREATE POLICY "Customers can read their own row"
ON public.customers
FOR SELECT
TO authenticated
USING (user_id = (SELECT auth.uid()));
CREATE POLICY "Customers can update their own row"
ON public.customers
FOR UPDATE
TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (user_id = (SELECT auth.uid()));

-- orders: signed-in customers can read only orders belonging to their customer row.
REVOKE ALL PRIVILEGES ON TABLE public.orders FROM anon, authenticated;
GRANT SELECT ON TABLE public.orders TO authenticated;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Customers can read their own orders" ON public.orders;
CREATE POLICY "Customers can read their own orders"
ON public.orders
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.customers AS customer
    WHERE customer.id = orders.customer_id
      AND customer.user_id = (SELECT auth.uid())
  )
);

-- order_items: signed-in customers can read only items belonging to their own orders.
REVOKE ALL PRIVILEGES ON TABLE public.order_items FROM anon, authenticated;
GRANT SELECT ON TABLE public.order_items TO authenticated;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Enable read access for authenticated users" ON public.order_items;
DROP POLICY IF EXISTS "Customers can read their own order items" ON public.order_items;
CREATE POLICY "Customers can read their own order items"
ON public.order_items
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.orders AS owned_order
    JOIN public.customers AS customer ON customer.id = owned_order.customer_id
    WHERE owned_order.id = order_items.order_id
      AND customer.user_id = (SELECT auth.uid())
  )
);

-- Keep the same access intent while making owner-count queries use indexes.
-- The first policy shape exposed correct rows but made exact-count probes scan million-row tables.

CREATE INDEX IF NOT EXISTS customers_user_id_idx ON public.customers (user_id);

DROP POLICY "Customers can read their own orders" ON public.orders;
CREATE POLICY "Customers can read their own orders"
ON public.orders
FOR SELECT
TO authenticated
USING (
  customer_id = (
    SELECT customer.id
    FROM public.customers AS customer
    WHERE customer.user_id = (SELECT auth.uid())
  )
);

DROP POLICY "Customers can read their own order items" ON public.order_items;
CREATE POLICY "Customers can read their own order items"
ON public.order_items
FOR SELECT
TO authenticated
USING (
  order_id = ANY(ARRAY(
    SELECT owned_order.id
    FROM public.orders AS owned_order
    JOIN public.customers AS customer ON customer.id = owned_order.customer_id
    WHERE customer.user_id = (SELECT auth.uid())
  ))
);
