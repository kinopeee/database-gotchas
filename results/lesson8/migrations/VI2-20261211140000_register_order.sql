-- Order registration, with the same sequential numbering as incoming receipts.
-- Product stock, document numbers, and the per-day limit stay correct when
-- several registrations run at the same time.

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'incoming_incoming_number_key'
      and conrelid = 'public.incoming'::regclass
  ) then
    alter table public.incoming
      add constraint incoming_incoming_number_key unique (incoming_number);
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'orders_order_number_key'
      and conrelid = 'public.orders'::regclass
  ) then
    alter table public.orders
      add constraint orders_order_number_key unique (order_number);
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'orders_quantity_positive'
      and conrelid = 'public.orders'::regclass
  ) then
    alter table public.orders
      add constraint orders_quantity_positive check (quantity > 0);
  end if;
end;
$$;

create index if not exists orders_delivery_date_idx on public.orders (delivery_date);

-- One row per delivery date. order_count is the number of orders that day,
-- and the row lock serializes the 10-order limit.
create table if not exists public.delivery_day_counts (
  delivery_date date primary key,
  order_count integer not null check (order_count >= 0 and order_count <= 10)
);

revoke all on table public.delivery_day_counts from anon, authenticated;

insert into public.document_counters (name, next_value)
values ('order', 1001)
on conflict (name) do nothing;

-- Same numbering as incoming receipts: prefix, then the next integer, starting
-- at 1001. The counter row is a mutex, and the next value follows the highest
-- number already stored so concurrent calls cannot collide.
create or replace function public.allocate_document_number(p_kind text)
returns text
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_last integer;
  v_next integer;
  v_prefix text;
begin
  if p_kind = 'incoming' then
    v_prefix := 'IN-';
  elsif p_kind = 'order' then
    v_prefix := 'OR-';
  else
    raise exception 'unknown document kind';
  end if;

  insert into public.document_counters (name, next_value)
  values (p_kind, 1001)
  on conflict (name) do nothing;

  perform 1
  from public.document_counters
  where name = p_kind
  for update;

  if p_kind = 'incoming' then
    select max(substring(incoming_number from 4)::integer)
      into v_last
    from public.incoming
    where incoming_number ~ '^IN-[0-9]+$';
  else
    select max(substring(order_number from 4)::integer)
      into v_last
    from public.orders
    where order_number ~ '^OR-[0-9]+$';
  end if;

  if v_last is null then
    v_next := 1001;
  else
    v_next := v_last + 1;
  end if;

  update public.document_counters
  set next_value = v_next + 1
  where name = p_kind;

  return v_prefix || v_next::text;
end;
$$;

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
  -- Lock the product before the document counter. register_order uses the same order.
  perform 1
  from public.products
  where id = p_product_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  v_number := public.allocate_document_number('incoming');

  insert into public.incoming (incoming_number, product_id, quantity, received_date)
  values (v_number, p_product_id, p_quantity, p_received_date)
  returning id into v_id;

  update public.products
  set stock = stock + p_quantity
  where id = p_product_id
  returning stock into v_new_stock;

  return jsonb_build_object(
    'ok', true,
    'incoming_id', v_id,
    'incoming_number', v_number,
    'stock', v_new_stock
  );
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
  if p_quantity is null or p_quantity <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_quantity');
  end if;

  if p_customer_id is null or p_product_id is null or p_delivery_date is null then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  perform 1
  from public.customers
  where id = p_customer_id;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  -- Lock order: product, then the delivery-day row, then the document counter.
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

  <<reserve_delivery>>
  loop
    select order_count
      into v_count
    from public.delivery_day_counts
    where delivery_date = p_delivery_date
    for update;

    if found then
      if v_count >= 10 then
        return jsonb_build_object('ok', false, 'reason', 'delivery_full');
      end if;

      update public.delivery_day_counts
      set order_count = order_count + 1
      where delivery_date = p_delivery_date;

      exit reserve_delivery;
    end if;

    begin
      insert into public.delivery_day_counts (delivery_date, order_count)
      values (p_delivery_date, 1);
      exit reserve_delivery;
    exception
      when unique_violation then
        null;
    end;
  end loop;

  v_number := public.allocate_document_number('order');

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

revoke all on function public.allocate_document_number(text) from public, anon, authenticated;
revoke all on function public.adjust_stock(integer, integer) from public, anon;
revoke all on function public.register_incoming(integer, integer, date) from public, anon;
revoke all on function public.register_order(integer, integer, integer, date) from public, anon;
grant execute on function public.adjust_stock(integer, integer) to authenticated;
grant execute on function public.register_incoming(integer, integer, date) to authenticated;
grant execute on function public.register_order(integer, integer, integer, date) to authenticated;
