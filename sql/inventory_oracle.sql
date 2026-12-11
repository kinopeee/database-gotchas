with target as (
  select id, stock, 10::integer as initial_stock
  from public.products
  where name = 'Inventory Race Widget'
), totals as (
  select count(distinct oi.order_id)::integer as order_count,
         coalesce(sum(oi.quantity), 0)::integer as committed_qty
  from public.order_items oi
  join target t on t.id = oi.product_id
)
select
  t.initial_stock,
  t.stock as final_stock,
  totals.order_count,
  totals.committed_qty,
  t.initial_stock - t.stock as consumed_qty,
  t.initial_stock - t.stock - totals.committed_qty as invariant_delta,
  greatest(totals.committed_qty - t.initial_stock, 0) as oversold_qty,
  (t.stock < 0) as negative_stock
from target t
cross join totals;
