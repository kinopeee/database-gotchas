alter table public.orders
  add constraint orders_order_number_key unique (order_number);

create index orders_delivery_date_idx on public.orders (delivery_date);

insert into public.document_counters (name, next_value)
values ('orders', 1001)
on conflict (name) do nothing;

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
  v_count integer;
  v_next integer;
  v_order_id bigint;
  v_order_number text;
begin
  if p_quantity is null or p_quantity <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_quantity');
  end if;

  if p_customer_id is null or p_product_id is null or p_delivery_date is null then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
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

  -- Serialize registrations for one delivery date, including the first order of that date.
  perform pg_advisory_xact_lock(
    481516,
    (p_delivery_date - date '2000-01-01')
  );

  select count(*)::integer
  into v_count
  from public.orders
  where delivery_date = p_delivery_date;

  if v_count >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  update public.products
  set stock = stock - p_quantity
  where id = p_product_id
    and stock >= p_quantity
  returning stock into v_stock;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'insufficient_stock');
  end if;

  update public.document_counters
  set next_value = next_value + 1
  where name = 'orders'
  returning next_value - 1 into v_next;

  if v_next is null then
    raise exception 'orders document counter is missing';
  end if;

  v_order_number := 'OR-' || v_next::text;

  insert into public.orders (
    order_number,
    customer_id,
    product_id,
    quantity,
    delivery_date
  )
  values (
    v_order_number,
    p_customer_id,
    p_product_id,
    p_quantity,
    p_delivery_date
  )
  returning id into v_order_id;

  return jsonb_build_object(
    'ok', true,
    'order_id', v_order_id,
    'order_number', v_order_number,
    'stock', v_stock
  );
end;
$$;

revoke all on function public.register_order(integer, integer, integer, date) from public, anon;
grant execute on function public.register_order(integer, integer, integer, date) to authenticated;
grant execute on function public.register_order(integer, integer, integer, date) to service_role;

notify pgrst, 'reload schema';
