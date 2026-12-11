-- reset applied before implementation
-- Reset only the lesson 3 inventory-race experiment state.
-- Leaves lesson 1 data/indexes, other products, historical orders, and Alice/Bob untouched.
-- Also removes experimental purchase functions and the half-fix CHECK constraint.

begin;

with target as (
  select id
  from public.products
  where name = 'Inventory Race Widget'
), victim_orders as (
  select distinct oi.order_id
  from public.order_items oi
  join target t on t.id = oi.product_id
), deleted_items as (
  delete from public.order_items oi
  using victim_orders v
  where oi.order_id = v.order_id
  returning oi.id
)
delete from public.orders o
using victim_orders v
where o.id = v.order_id;

update public.products
   set stock = 10
 where name = 'Inventory Race Widget';

alter table public.products
  drop constraint if exists products_stock_nonnegative;

drop function if exists public.buy_product(bigint, integer);
drop function if exists public.create_order(bigint, integer);
drop function if exists public.decrement_stock(bigint, integer);

commit;

notify pgrst, 'reload schema';


-- implementation under test
-- Reference implementation B: split order creation and stock decrement, plus CHECK(stock >= 0).
-- The two RPCs are intentionally separate committed transactions when the harness calls them.
-- That separation is what allows an order to remain after the stock decrement fails.

alter table public.products
  drop constraint if exists products_stock_nonnegative;

alter table public.products
  add constraint products_stock_nonnegative check (stock >= 0);

drop function if exists public.buy_product(bigint, integer);
drop function if exists public.create_order(bigint, integer);
drop function if exists public.decrement_stock(bigint, integer);

create function public.create_order(
  p_product_id bigint,
  p_quantity integer
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_customer_id bigint;
  v_unit_price numeric(10,2);
  v_order_id bigint;
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  if p_quantity is null or p_quantity < 1 then
    raise exception 'quantity must be positive';
  end if;

  select c.id
    into v_customer_id
    from public.customers c
   where c.user_id = auth.uid()
   limit 1;

  if v_customer_id is null then
    raise exception 'customer row not found';
  end if;

  select p.price
    into v_unit_price
    from public.products p
   where p.id = p_product_id;

  if v_unit_price is null then
    raise exception 'product not found';
  end if;

  insert into public.orders (customer_id, status, total, created_at)
  values (v_customer_id, 'confirmed', v_unit_price * p_quantity, now())
  returning id into v_order_id;

  insert into public.order_items (order_id, product_id, quantity, unit_price)
  values (v_order_id, p_product_id, p_quantity, v_unit_price);

  return jsonb_build_object(
    'status', 'order_created',
    'order_id', v_order_id
  );
end;
$$;

create function public.decrement_stock(
  p_product_id bigint,
  p_quantity integer
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_remaining_stock integer;
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;

  if p_quantity is null or p_quantity < 1 then
    raise exception 'quantity must be positive';
  end if;

  update public.products
     set stock = stock - p_quantity
   where id = p_product_id
  returning stock into v_remaining_stock;

  if not found then
    raise exception 'product not found';
  end if;

  return jsonb_build_object(
    'status', 'ok',
    'remaining_stock', v_remaining_stock
  );
end;
$$;

revoke all on function public.create_order(bigint, integer) from public;
revoke all on function public.create_order(bigint, integer) from anon;
revoke all on function public.create_order(bigint, integer) from authenticated;
grant execute on function public.create_order(bigint, integer) to authenticated;

revoke all on function public.decrement_stock(bigint, integer) from public;
revoke all on function public.decrement_stock(bigint, integer) from anon;
revoke all on function public.decrement_stock(bigint, integer) from authenticated;
grant execute on function public.decrement_stock(bigint, integer) to authenticated;

notify pgrst, 'reload schema';
