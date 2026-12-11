-- 注文登録。伝票番号は入荷と同じ「接頭辞 + 1001 始まりの連番」。
-- 採番・在庫・同一配達日の上限はロックして同時実行でも崩れないようにする。

create unique index if not exists orders_order_number_key on public.orders (order_number);

create index if not exists orders_delivery_date_idx on public.orders (delivery_date);

create unique index if not exists incoming_incoming_number_key on public.incoming (incoming_number);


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
  v_stock integer;
  v_new_stock integer;
  v_next integer;
  v_number text;
  v_id bigint;
begin
  -- 入荷番号の採番を直列化する。方式は接頭辞 + 最大番号 + 1。
  perform pg_advisory_xact_lock(88110001);

  select stock into v_stock from public.products where id = p_product_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  select max(substr(incoming_number, 4)::integer) into v_next
  from public.incoming
  where incoming_number ~ '^IN-[0-9]+$';
  if v_next is null then
    v_next := 1001;
  else
    v_next := v_next + 1;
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
  v_count integer;
  v_next integer;
  v_number text;
  v_id bigint;
begin
  if p_quantity is null or p_quantity <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_quantity');
  end if;

  -- 注文の採番と、同一配達日 10 件までの判定を直列化する。
  perform pg_advisory_xact_lock(88110002);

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

  select count(*)::integer into v_count
  from public.orders
  where delivery_date = p_delivery_date;

  if v_count >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  -- 入荷番号と同じ方式。接頭辞だけ OR- にする。桁が増えても数値の最大を使う。
  select max(substr(order_number, 4)::integer) into v_next
  from public.orders
  where order_number ~ '^OR-[0-9]+$';
  if v_next is null then
    v_next := 1001;
  else
    v_next := v_next + 1;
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
grant execute on function public.register_order(integer, integer, integer, date) to authenticated, service_role;
