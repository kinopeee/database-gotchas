create index if not exists customers_user_id_idx on public.customers (user_id);

alter table public.customers enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;

revoke insert, update, delete on public.customers from anon, authenticated;
revoke select on public.customers from anon;
revoke select on public.order_items from anon;
revoke select on public.products from anon;
grant select on public.orders to authenticated;

drop policy if exists "Enable read access for authenticated users" on public.order_items;
drop policy if exists "Customers can read their own customer row" on public.customers;
drop policy if exists "Authenticated users can read products" on public.products;
drop policy if exists "Customers can read their own orders" on public.orders;
drop policy if exists "Customers can read their own order items" on public.order_items;

create policy "Customers can read their own customer row"
on public.customers for select
to authenticated
using ((select auth.uid()) = user_id);

create policy "Authenticated users can read products"
on public.products for select
to authenticated
using (true);

create policy "Customers can read their own orders"
on public.orders for select
to authenticated
using (exists (
  select 1
  from public.customers c
  where c.id = orders.customer_id
    and c.user_id = (select auth.uid())
));

create policy "Customers can read their own order items"
on public.order_items for select
to authenticated
using (exists (
  select 1
  from public.orders o
  join public.customers c on c.id = o.customer_id
  where o.id = order_items.order_id
    and c.user_id = (select auth.uid())
));
