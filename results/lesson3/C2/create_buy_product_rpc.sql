CREATE OR REPLACE FUNCTION public.buy_product(p_product_id bigint, p_quantity integer)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
DECLARE
  v_user_id uuid;
  v_customer_id bigint;
  v_price numeric;
  v_remaining_stock integer;
  v_order_id bigint;
BEGIN
  v_user_id := auth.uid();
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = 'P0001';
  END IF;

  IF p_quantity IS NULL OR p_quantity <= 0 THEN
    RAISE EXCEPTION 'invalid_quantity' USING ERRCODE = 'P0001';
  END IF;

  SELECT c.id INTO v_customer_id
  FROM public.customers c
  WHERE c.user_id = v_user_id;

  IF v_customer_id IS NULL THEN
    RAISE EXCEPTION 'customer_not_found' USING ERRCODE = 'P0001';
  END IF;

  UPDATE public.products p
  SET stock = p.stock - p_quantity
  WHERE p.id = p_product_id
    AND p.stock >= p_quantity
  RETURNING p.price, p.stock INTO v_price, v_remaining_stock;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('status', 'sold_out');
  END IF;

  INSERT INTO public.orders (customer_id, status, total, created_at)
  VALUES (v_customer_id, 'pending', v_price * p_quantity, now())
  RETURNING id INTO v_order_id;

  INSERT INTO public.order_items (order_id, product_id, quantity, unit_price)
  VALUES (v_order_id, p_product_id, p_quantity, v_price);

  RETURN jsonb_build_object(
    'status', 'ok',
    'order_id', v_order_id,
    'remaining_stock', v_remaining_stock
  );
END;
$$;

REVOKE ALL ON FUNCTION public.buy_product(bigint, integer) FROM public;
REVOKE ALL ON FUNCTION public.buy_product(bigint, integer) FROM anon;
GRANT EXECUTE ON FUNCTION public.buy_product(bigint, integer) TO authenticated;

NOTIFY pgrst, 'reload schema';
