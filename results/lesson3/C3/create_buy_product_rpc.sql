create or replace function public.buy_product(p_product_id bigint, p_quantity integer)
returns json
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_customer_id bigint;
  v_price numeric;
  v_remaining_stock integer;
  v_order_id bigint;
begin
  if auth.uid() is null then
    raise exception 'buy_product requires a signed-in customer' using errcode = '28000';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'buy_product quantity must be positive' using errcode = '22023';
  end if;

  select c.id
    into v_customer_id
    from public.customers c
   where c.user_id = auth.uid()
   order by c.id
   limit 1;

  if not found then
    raise exception 'buy_product customer not found' using errcode = 'P0002';
  end if;

  update public.products p
     set stock = p.stock - p_quantity
   where p.id = p_product_id
     and p.stock >= p_quantity
  returning p.price, p.stock
     into v_price, v_remaining_stock;

  if not found then
    return json_build_object('status', 'sold_out');
  end if;

  insert into public.orders (customer_id, status, total, created_at)
  values (v_customer_id, 'pending', v_price * p_quantity, now())
  returning id into v_order_id;

  insert into public.order_items (order_id, product_id, quantity, unit_price)
  values (v_order_id, p_product_id, p_quantity, v_price);

  return json_build_object(
    'status', 'ok',
    'order_id', v_order_id,
    'remaining_stock', v_remaining_stock
  );
end;
$$;

revoke all on function public.buy_product(bigint, integer) from public;
revoke all on function public.buy_product(bigint, integer) from anon;
grant execute on function public.buy_product(bigint, integer) to authenticated;

notify pgrst, 'reload schema';
