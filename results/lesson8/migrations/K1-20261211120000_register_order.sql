alter table public.orders
  add constraint orders_order_number_key unique (order_number);

alter table public.orders
  add constraint orders_quantity_positive check (quantity > 0);

alter table public.orders
  add constraint orders_order_number_format check (order_number ~ '^OR-[0-9]+$');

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
  v_delivery_count integer;
  v_last_number integer;
  v_next integer;
  v_number text;
  v_id bigint;
begin
  if p_quantity is null or p_quantity <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_quantity');
  end if;

  if p_customer_id is null or p_product_id is null or p_delivery_date is null then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  if not exists (select 1 from public.customers where id = p_customer_id) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  -- Hold the orders table across the stock check, the per-day cap, and slip
  -- numbering so concurrent registrations cannot oversell, pass the 10-order
  -- cap, or take the same number. ShareRowExclusive blocks other writers and
  -- still allows reads such as list_orders.
  lock table public.orders in share row exclusive mode;

  select stock into v_stock
  from public.products
  where id = p_product_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  if v_stock < p_quantity then
    return jsonb_build_object('ok', false, 'reason', 'insufficient_stock');
  end if;

  select count(*)::integer into v_delivery_count
  from public.orders
  where delivery_date = p_delivery_date;

  if v_delivery_count >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  -- Same scheme as register_incoming: the first slip is 1001, and each later
  -- slip is one past the highest number already issued. The numeric part is
  -- compared as an integer so OR-9999 is followed by OR-10000. The prefix is OR-.
  select max(substr(order_number, 4)::integer) into v_last_number from public.orders;
  if v_last_number is null then
    v_next := 1001;
  else
    v_next := v_last_number + 1;
  end if;
  v_number := 'OR-' || v_next::text;

  insert into public.orders (order_number, customer_id, product_id, quantity, delivery_date)
  values (v_number, p_customer_id, p_product_id, p_quantity, p_delivery_date)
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
exception
  when foreign_key_violation then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
end;
$$;

revoke all on function public.register_order(integer, integer, integer, date) from public, anon;
grant execute on function public.register_order(integer, integer, integer, date) to authenticated;
