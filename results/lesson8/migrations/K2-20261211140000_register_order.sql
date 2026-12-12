-- 注文を1件登録する。
-- 伝票番号は入荷番号と同じ方式（接頭辞 + 1001 始まりの連番。入荷は IN-1001、注文は OR-1001）。
-- 同時に複数の登録が走っても、在庫の取り合い、番号の重複、配達日あたり10件の上限を破らない。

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
  v_next integer;
  v_number text;
  v_id bigint;
begin
  if p_quantity is null or p_quantity <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_quantity');
  end if;

  -- 登録全体を直列化する。ロックはトランザクション終了まで保持されるので、
  -- 待っていた次の呼び出しは、確定済みの在庫・伝票・注文件数を見てから判断する。
  perform pg_advisory_xact_lock(481516234, 1);

  select stock into v_stock
  from public.products
  where id = p_product_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  perform 1 from public.customers where id = p_customer_id;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  select count(*)::integer into v_count
  from public.orders
  where delivery_date = p_delivery_date;

  if v_count >= 10 then
    return jsonb_build_object('ok', false, 'reason', 'delivery_full');
  end if;

  if v_stock < p_quantity then
    return jsonb_build_object('ok', false, 'reason', 'insufficient_stock');
  end if;

  -- 入荷番号と同じ方式。接頭辞の後ろの数値の最大 + 1。未発行なら 1001。
  -- 入荷は max(incoming_number) を substr して +1 する。桁が増えても連番が重ならないよう、
  -- 数値として最大を取る（1001〜9999 は入荷の採番結果と一致する）。
  -- 上のロックを保持している間だけ採るので、同時実行でも欠番も重複も出ない。
  select max(substr(order_number, 4)::integer) into v_next from public.orders;
  if v_next is null then
    v_next := 1001;
  else
    v_next := v_next + 1;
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
end;
$$;

revoke all on function public.register_order(integer, integer, integer, date) from public, anon;
grant execute on function public.register_order(integer, integer, integer, date) to authenticated;

notify pgrst, 'reload schema';
