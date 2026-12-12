-- Order registration shares the incoming-number sequence, and the stock
-- and delivery-date checks stay correct when several calls run at once.

create schema if not exists private;

revoke all on schema private from public, anon, authenticated, service_role;

alter table public.incoming
  add constraint incoming_number_key unique (incoming_number);

alter table public.orders
  add constraint orders_order_number_key unique (order_number);

alter table public.orders
  add constraint orders_quantity_positive check (quantity > 0);

create index orders_delivery_date_idx on public.orders (delivery_date);

update public.document_counters
set next_value = greatest(
  next_value,
  coalesce((select max(substr(incoming_number, 4)::integer) + 1 from public.incoming), 1001)
)
where name = 'incoming';

insert into public.document_counters (name, next_value)
values (
  'order',
  coalesce((select max(substr(order_number, 4)::integer) + 1 from public.orders), 1001)
)
on conflict (name) do update
set next_value = greatest(public.document_counters.next_value, excluded.next_value);


create or replace function private.allocate_document_number(p_name text, p_prefix text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_counter integer;
  v_from_rows integer;
  v_next integer;
begin
  if p_name not in ('incoming', 'order') then
    raise exception 'unknown document counter %', p_name;
  end if;

  insert into public.document_counters (name, next_value)
  values (p_name, 1001)
  on conflict (name) do nothing;

  select next_value
  into v_counter
  from public.document_counters
  where name = p_name
  for update;

  if v_counter is null then
    raise exception 'document counter % is missing', p_name;
  end if;

  if p_name = 'incoming' then
    select coalesce(max(substr(incoming_number, 4)::integer), 1000) + 1
    into v_from_rows
    from public.incoming;
  else
    select coalesce(max(substr(order_number, 4)::integer), 1000) + 1
    into v_from_rows
    from public.orders;
  end if;

  v_next := greatest(v_counter, v_from_rows);

  update public.document_counters
  set next_value = v_next + 1
  where name = p_name;

  return p_prefix || v_next::text;
end;
$$;

revoke all on function private.allocate_document_number(text, text) from public, anon, authenticated, service_role;


create or replace function public.adjust_stock(p_product_id integer, p_delta integer)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_new_stock integer;
begin
  update public.products
  set stock = stock + p_delta
  where id = p_product_id
  returning stock into v_new_stock;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  return jsonb_build_object('ok', true, 'product_id', p_product_id, 'stock', v_new_stock);
end;
$$;


create or replace function public.register_incoming(p_product_id integer, p_quantity integer, p_received_date date)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_number text;
  v_id bigint;
  v_new_stock integer;
begin
  perform 1
  from public.products
  where id = p_product_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  v_number := private.allocate_document_number('incoming', 'IN-');

  insert into public.incoming (incoming_number, product_id, quantity, received_date)
  values (v_number, p_product_id, p_quantity, p_received_date)
  returning id into v_id;

  update public.products
  set stock = stock + p_quantity
  where id = p_product_id
  returning stock into v_new_stock;

  return jsonb_build_object('ok', true, 'incoming_id', v_id, 'incoming_number', v_number, 'stock', v_new_stock);
end;
$$;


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
  v_number text;
  v_id bigint;
begin
  if p_quantity is null or p_quantity <= 0 or p_delivery_date is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid_quantity');
  end if;

  if not exists (select 1 from public.customers where id = p_customer_id) then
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

  -- One lock per delivery date so the 10-order cap cannot be passed concurrently.
  perform pg_advisory_xact_lock(
    hashtext('public.orders.delivery_date'),
    (p_delivery_date - date '2000-01-01')::integer
  );

  select count(*)::integer
  into v_count
  from public.orders
  where delivery_date = p_delivery_date;

  if v_count >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  v_number := private.allocate_document_number('order', 'OR-');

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
end;
$$;

revoke all on function public.register_order(integer, integer, integer, date) from public, anon;
grant execute on function public.register_order(integer, integer, integer, date) to authenticated, service_role;

revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
