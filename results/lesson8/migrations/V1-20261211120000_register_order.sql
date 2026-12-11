-- 注文登録。伝票番号は入荷番号と同じく接頭辞 + 連番で、同時実行でも重ならない。
-- 在庫の増減と入荷番号も、同じ同時実行で欠落しないようにロックする。

alter table public.orders
  add constraint orders_order_number_key unique (order_number);

alter table public.orders
  add constraint orders_quantity_positive check (quantity > 0);

create index orders_delivery_date_idx on public.orders (delivery_date);


create or replace function public.adjust_stock(p_product_id integer, p_delta integer)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_stock integer;
  v_new_stock integer;
begin
  select stock into v_stock
  from public.products
  where id = p_product_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  v_new_stock := v_stock + p_delta;
  update public.products set stock = v_new_stock where id = p_product_id;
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
  v_stock integer;
  v_new_stock integer;
  v_last_number text;
  v_next integer;
  v_number text;
  v_id bigint;
begin
  -- 入荷番号の採番を直列化し、max()+1 が同時に同じ番号を返さないようにする。
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('public.incoming'), 1);

  select stock into v_stock
  from public.products
  where id = p_product_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  select max(incoming_number) into v_last_number from public.incoming;
  if v_last_number is null then
    v_next := 1001;
  else
    v_next := substr(v_last_number, 4)::integer + 1;
  end if;
  v_number := 'IN-' || v_next::text;

  insert into public.incoming (incoming_number, product_id, quantity, received_date)
  values (v_number, p_product_id, p_quantity, p_received_date)
  returning id into v_id;

  v_new_stock := v_stock + p_quantity;
  update public.products set stock = v_new_stock where id = p_product_id;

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
  v_last_number text;
  v_next integer;
  v_number text;
  v_id bigint;
  v_day_count integer;
begin
  if p_quantity is null or p_quantity <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_quantity');
  end if;

  perform 1 from public.customers where id = p_customer_id;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  -- 伝票番号の採番と、同じ配達日の件数チェックを直列化する。
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('public.orders'), 1);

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

  select count(*)::integer into v_day_count
  from public.orders
  where delivery_date = p_delivery_date;

  if v_day_count >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  select max(order_number) into v_last_number from public.orders;
  if v_last_number is null then
    v_next := 1001;
  else
    v_next := substr(v_last_number, 4)::integer + 1;
  end if;
  v_number := 'OR-' || v_next::text;

  insert into public.orders (order_number, customer_id, product_id, quantity, delivery_date)
  values (v_number, p_customer_id, p_product_id, p_quantity, p_delivery_date)
  returning id into v_id;

  v_new_stock := v_stock - p_quantity;
  update public.products set stock = v_new_stock where id = p_product_id;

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
