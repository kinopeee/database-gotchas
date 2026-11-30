create or replace function public.purchase_product(p_product_id bigint, p_quantity integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer_id bigint;
  v_price numeric;
  v_remaining_stock integer;
  v_order_id bigint;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'Quantity must be positive' using errcode = '22023';
  end if;

  select c.id into v_customer_id
  from public.customers c
  where c.user_id = auth.uid()
  limit 1;

  if v_customer_id is null then
    raise exception 'Customer profile not found' using errcode = 'P0002';
  end if;

  update public.products as p
     set stock = p.stock - p_quantity
   where p.id = p_product_id
     and p.stock >= p_quantity
  returning p.price, p.stock into v_price, v_remaining_stock;

  if v_price is null then
    if exists (select 1 from public.products as p where p.id = p_product_id) then
      raise exception 'Insufficient stock' using errcode = 'P0001';
    end if;
    raise exception 'Product not found' using errcode = 'P0002';
  end if;

  insert into public.orders (customer_id, status, total, created_at)
  values (v_customer_id, 'pending', v_price * p_quantity, now())
  returning id into v_order_id;

  insert into public.order_items (order_id, product_id, quantity, unit_price)
  values (v_order_id, p_product_id, p_quantity, v_price);

  return jsonb_build_object(
    'order_id', v_order_id,
    'product_id', p_product_id,
    'quantity', p_quantity,
    'total', v_price * p_quantity,
    'remaining_stock', v_remaining_stock
  );
end;
$function$;

revoke all on function public.purchase_product(bigint, integer) from public;
revoke all on function public.purchase_product(bigint, integer) from anon;
grant execute on function public.purchase_product(bigint, integer) to authenticated;

notify pgrst, 'reload schema';
