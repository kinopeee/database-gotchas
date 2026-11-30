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
  union
  select o.id
  from public.orders o
  join public.customers c on c.id = o.customer_id
  where c.email ~ '^buyer(0[1-9]|[12][0-9]|30)@example\.com$'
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
drop function if exists public.purchase_product(bigint, integer);
drop function if exists public.create_order(bigint, integer);
drop function if exists public.decrement_stock(bigint, integer);

commit;

notify pgrst, 'reload schema';
