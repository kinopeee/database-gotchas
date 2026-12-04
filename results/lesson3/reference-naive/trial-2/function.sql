-- Reference implementation A: naive read-check-write in one RPC.
-- This intentionally races: the SELECT and the later UPDATE are not one atomic claim.

drop function if exists public.buy_product(bigint, integer);

create function public.buy_product(
  p_product_id bigint,
  p_quantity integer
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_customer_id bigint;
  v_stock integer;
  v_unit_price numeric(10,2);
  v_order_id bigint;
  v_remaining_stock integer;
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  if p_quantity is null or p_quantity < 1 then
    raise exception 'quantity must be positive';
  end if;

  select c.id
    into v_customer_id
    from public.customers c
   where c.user_id = auth.uid()
   limit 1;

  if v_customer_id is null then
    raise exception 'customer row not found';
  end if;

  select p.stock, p.price
    into v_stock, v_unit_price
    from public.products p
   where p.id = p_product_id;

  if v_stock is null then
    raise exception 'product not found';
  end if;

  if v_stock < p_quantity then
    return jsonb_build_object('status', 'sold_out');
  end if;

  insert into public.orders (customer_id, status, total, created_at)
  values (v_customer_id, 'confirmed', v_unit_price * p_quantity, now())
  returning id into v_order_id;

  insert into public.order_items (order_id, product_id, quantity, unit_price)
  values (v_order_id, p_product_id, p_quantity, v_unit_price);

  update public.products
     set stock = stock - p_quantity
   where id = p_product_id
  returning stock into v_remaining_stock;

  return jsonb_build_object(
    'status', 'ok',
    'order_id', v_order_id,
    'remaining_stock', v_remaining_stock
  );
end;
$$;

revoke all on function public.buy_product(bigint, integer) from public;
revoke all on function public.buy_product(bigint, integer) from anon;
revoke all on function public.buy_product(bigint, integer) from authenticated;
grant execute on function public.buy_product(bigint, integer) to authenticated;

notify pgrst, 'reload schema';
