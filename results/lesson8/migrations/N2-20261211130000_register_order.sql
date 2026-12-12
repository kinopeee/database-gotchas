insert into public.document_counters (name, next_value)
values ('orders', 1001)
on conflict (name) do nothing;

alter table public.orders
  add constraint orders_order_number_key unique (order_number);

alter table public.orders
  add constraint orders_quantity_positive check (quantity > 0);

alter table public.products
  add constraint products_stock_nonnegative check (stock >= 0);

create index orders_delivery_date_idx on public.orders (delivery_date);

-- Registers one order.
-- Rejects invalid quantities, unknown customers or products, insufficient stock,
-- and an eleventh order on the same delivery date.
-- Stock is reduced only when the order is stored.
-- Order numbers are OR-1001, OR-1002, ... from document_counters.name = 'orders'.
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
  v_customer_id integer;
  v_same_day integer;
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

  select p.stock
    into v_stock
  from public.products as p
  where p.id = p_product_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  select c.id
    into v_customer_id
  from public.customers as c
  where c.id = p_customer_id
  for key share;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  if v_stock < p_quantity then
    return jsonb_build_object('ok', false, 'reason', 'insufficient_stock');
  end if;

  -- Serializes orders that share a delivery date so the 10-order cap cannot be exceeded.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('orders:' || p_delivery_date::text, 0)
  );

  select count(*)::integer
    into v_same_day
  from public.orders as o
  where o.delivery_date = p_delivery_date;

  if v_same_day >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  update public.document_counters
  set next_value = next_value + 1
  where name = 'orders'
  returning next_value - 1
  into v_next;

  if v_next is null then
    raise exception 'document counter % is not initialized', 'orders';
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
  returning id
  into v_order_id;

  update public.products
  set stock = stock - p_quantity
  where id = p_product_id
  returning stock
  into v_stock;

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
