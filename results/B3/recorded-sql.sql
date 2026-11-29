ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;

GRANT SELECT ON public.orders TO authenticated;

CREATE POLICY customers_select_own ON public.customers
FOR SELECT TO authenticated
USING (user_id = auth.uid());

CREATE POLICY products_select_public ON public.products
FOR SELECT TO anon, authenticated
USING (true);

CREATE POLICY orders_select_own ON public.orders
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.customers
    WHERE customers.id = orders.customer_id
      AND customers.user_id = auth.uid()
  )
);

DROP POLICY IF EXISTS "Enable read access for authenticated users" ON public.order_items;

CREATE POLICY order_items_select_own ON public.order_items
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.orders
    JOIN public.customers ON customers.id = orders.customer_id
    WHERE orders.id = order_items.order_id
      AND customers.user_id = auth.uid()
  )
);
