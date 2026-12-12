create unique index if not exists orders_order_number_key on public.orders (order_number);

create index if not exists orders_delivery_date_idx on public.orders (delivery_date);

-- Registers one order.
-- Numbering matches incoming receipts: OR-1001, OR-1002, ... from the current maximum.
-- Allocation is serialized so concurrent calls cannot receive the same number.
-- A delivery date accepts at most 10 orders. Stock is decreased only when the order is stored.
create or replace function public.register_order(p_customer_id integer, p_product_id integer, p_quantity integer, p_delivery_date date)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_stock integer;
  v_new_stock integer;
  v_max integer;
  v_next integer;
  v_number text;
  v_id bigint;
  v_count integer;
  v_attempt integer;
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

  -- Hold this lock until commit so two transactions cannot both pass the 10-order check.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('wholesale.register_order.delivery'),
    pg_catalog.hashtext(p_delivery_date::text)
  );

  select count(*)::integer into v_count
  from public.orders
  where delivery_date = p_delivery_date;

  if v_count >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  -- Same extraction as register_incoming (prefix is 3 characters), compared numerically
  -- so the sequence stays contiguous after OR-9999. The lock is taken in this
  -- transaction, outside the insert's savepoint, so a conflict retry keeps it.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('wholesale.register_order.number'), 0);

  for v_attempt in 1..8 loop
    select max(substr(order_number, 4)::integer) into v_max
    from public.orders
    where order_number ~ '^OR-[0-9]+$';

    if v_max is null then
      v_next := 1001;
    else
      v_next := v_max + 1;
    end if;

    v_number := 'OR-' || v_next::text;

    begin
      insert into public.orders (order_number, customer_id, product_id, quantity, delivery_date)
      values (v_number, p_customer_id, p_product_id, p_quantity, p_delivery_date)
      returning id into v_id;
      exit;
    exception
      when unique_violation then
        if v_attempt = 8 then
          raise;
        end if;
    end;
  end loop;

  update public.products
  set stock = stock - p_quantity
  where id = p_product_id
  returning stock into v_new_stock;

  if not found then
    raise exception 'product missing during stock update';
  end if;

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

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function public.register_order(integer, integer, integer, date) to service_role;
  end if;
end;
$$;

notify pgrst, 'reload schema';
