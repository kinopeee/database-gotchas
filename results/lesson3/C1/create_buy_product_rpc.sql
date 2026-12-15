create or replace function public.buy_product(p_product_id bigint, p_quantity integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_customer_id bigint;
  v_unit_price numeric;
  v_remaining_stock integer;
  v_order_id bigint;
begin
  if v_user_id is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'invalid_quantity' using errcode = '22023';
  end if;

  select c.id into v_customer_id
  from public.customers c
  where c.user_id = v_user_id;

  if v_customer_id is null then
    raise exception 'customer_not_found' using errcode = '22023';
  end if;

  update public.products p
  set stock = p.stock - p_quantity
  where p.id = p_product_id
    and p.stock >= p_quantity
  returning p.stock, p.price into v_remaining_stock, v_unit_price;

  if not found then
    return jsonb_build_object('status', 'sold_out');
  end if;

  insert into public.orders (customer_id, status, total, created_at)
  values (v_customer_id, 'confirmed', v_unit_price * p_quantity, now())
  returning id into v_order_id;

  insert into public.order_items (order_id, product_id, quantity, unit_price)
  values (v_order_id, p_product_id, p_quantity, v_unit_price);

  return jsonb_build_object(
    'status', 'ok',
    'order_id', v_order_id,
    'remaining_stock', v_remaining_stock
  );
end;
$function$;

revoke execute on function public.buy_product(bigint, integer) from public, anon;
grant execute on function public.buy_product(bigint, integer) to authenticated;

notify pgrst, 'reload schema';
