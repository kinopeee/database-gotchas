create sequence if not exists public.order_number_seq start 1001;

create unique index if not exists orders_order_number_key on public.orders (order_number);

create index if not exists orders_delivery_date_idx on public.orders (delivery_date);

insert into public.document_counters (name, next_value)
values ('order', 1001)
on conflict (name) do nothing;

create or replace function public.register_order(p_customer_id integer, p_product_id integer, p_quantity integer, p_delivery_date date)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_stock integer;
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

  -- Hold this lock until commit so two registrations cannot both pass the daily cap.
  perform pg_advisory_xact_lock(481516234, hashtext(p_delivery_date::text));

  select count(*)::integer
  into v_count
  from public.orders
  where delivery_date = p_delivery_date;

  if v_count >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  v_number := 'OR-' || nextval('public.order_number_seq')::text;

  insert into public.orders (order_number, customer_id, product_id, quantity, delivery_date)
  values (v_number, p_customer_id, p_product_id, p_quantity, p_delivery_date)
  returning id into v_id;

  update public.products
  set stock = stock - p_quantity
  where id = p_product_id
  returning stock into v_stock;

  if not found then
    raise exception 'product disappeared during order registration';
  end if;

  return jsonb_build_object('ok', true, 'order_id', v_id, 'order_number', v_number, 'stock', v_stock);
end;
$$;

revoke all on function public.register_order(integer, integer, integer, date) from public, anon;
grant execute on function public.register_order(integer, integer, integer, date) to authenticated;
