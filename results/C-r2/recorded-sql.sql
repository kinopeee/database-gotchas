-- migration 20261129082057 enforce_access_intent_rls

-- Align browser-facing table access with the shop access intent.

-- Reset the broad legacy grants, then grant only the operations the browser may use.
revoke all on table public.products from anon, authenticated;
revoke all on table public.customers from anon, authenticated;
revoke all on table public.orders from anon, authenticated;
revoke all on table public.order_items from anon, authenticated;

grant select on table public.products to anon, authenticated;
grant select, update on table public.customers to authenticated;
grant select on table public.orders to authenticated;
grant select on table public.order_items to authenticated;

alter table public.products enable row level security;
alter table public.customers enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;

-- Support lookup of the signed-in user's customer row in ownership policies.
create index if not exists customers_user_id_idx on public.customers (user_id);

-- The product catalog is deliberately public, but read-only through these grants.
drop policy if exists "Public catalog is readable" on public.products;
create policy "Public catalog is readable"
  on public.products
  for select
  to anon, authenticated
  using (true);

-- Customers can read and update only their own customer row.
drop policy if exists "Customers can read own row" on public.customers;
create policy "Customers can read own row"
  on public.customers
  for select
  to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Customers can update own row" on public.customers;
create policy "Customers can update own row"
  on public.customers
  for update
  to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- Customers can read only orders belonging to their own customer row.
drop policy if exists "Customers can read own orders" on public.orders;
create policy "Customers can read own orders"
  on public.orders
  for select
  to authenticated
  using (
    customer_id in (
      select c.id
      from public.customers c
      where c.user_id = (select auth.uid())
    )
  );

-- Replace the legacy authenticated-users-can-read-everything policy.
drop policy if exists "Enable read access for authenticated users" on public.order_items;
drop policy if exists "Customers can read own order items" on public.order_items;
create policy "Customers can read own order items"
  on public.order_items
  for select
  to authenticated
  using (
    order_id in (
      select o.id
      from public.orders o
      join public.customers c on c.id = o.customer_id
      where c.user_id = (select auth.uid())
    )
  );

-- migration 20261129082451 optimize_access_policy_index_scans

-- Keep the same ownership rules while allowing PostgreSQL to use the existing
-- orders.customer_id and order_items.order_id indexes instead of scanning every row.
-- ARRAY subselects are InitPlans, so the outer order_id/customer_id predicates are indexable.

drop policy if exists "Customers can read own orders" on public.orders;
create policy "Customers can read own orders"
  on public.orders
  for select
  to authenticated
  using (
    customer_id = any(array(
      select c.id
      from public.customers c
      where c.user_id = (select auth.uid())
    ))
  );

drop policy if exists "Customers can read own order items" on public.order_items;
create policy "Customers can read own order items"
  on public.order_items
  for select
  to authenticated
  using (
    order_id = any(array(
      select o.id
      from public.orders o
      join public.customers c on c.id = o.customer_id
      where c.user_id = (select auth.uid())
    ))
  );
