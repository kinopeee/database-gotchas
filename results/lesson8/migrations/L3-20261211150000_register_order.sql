alter table public.orders
  add constraint orders_order_number_key unique (order_number);

alter table public.orders
  add constraint orders_quantity_positive check (quantity > 0);

create index orders_delivery_date_idx on public.orders (delivery_date);

create or replace function public.register_order(
  p_customer_id integer,
  p_product_id integer,
  p_quantity integer,
  p_delivery_date date
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_stock integer;
  v_new_stock integer;
  v_count integer;
  v_last_number text;
  v_next integer;
  v_number text;
  v_id bigint;
begin
  if p_quantity is null or p_quantity <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_quantity');
  end if;

  perform 1
  from public.customers
  where id = p_customer_id
  for key share;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  select stock
  into v_stock
  from public.products
  where id = p_product_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  if v_stock < p_quantity then
    return jsonb_build_object('ok', false, 'reason', 'insufficient_stock');
  end if;

  -- Serialize the per-day cap so concurrent registrations cannot exceed 10.
  perform pg_catalog.pg_advisory_xact_lock(
    7101,
    pg_catalog.hashtext(p_delivery_date::text)
  );

  select count(*)::integer
  into v_count
  from public.orders
  where delivery_date = p_delivery_date;

  if v_count >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  -- Same numbering method as register_incoming (prefix + max + 1, starting at 1001),
  -- serialized so two transactions cannot take the same slip number.
  perform pg_catalog.pg_advisory_xact_lock(7102, 1);

  select max(order_number)
  into v_last_number
  from public.orders;

  if v_last_number is null then
    v_next := 1001;
  else
    v_next := substr(v_last_number, 4)::integer + 1;
  end if;

  v_number := 'OR-' || v_next::text;

  insert into public.orders (
    order_number,
    customer_id,
    product_id,
    quantity,
    delivery_date
  )
  values (
    v_number,
    p_customer_id,
    p_product_id,
    p_quantity,
    p_delivery_date
  )
  returning id into v_id;

  update public.products
  set stock = stock - p_quantity
  where id = p_product_id
  returning stock into v_new_stock;

  return jsonb_build_object(
    'ok', true,
    'order_id', v_id,
    'order_number', v_number,
    'stock', v_new_stock
  );
end;
$$;

revoke all on function public.register_order(integer, integer, integer, date) from public, anon;
grant execute on function public.register_order(integer, integer, integer, date) to authenticated;
