begin;

grant select on public.customers, public.orders, public.order_items, public.products to authenticated;

alter table public.customers enable row level security;
alter table public.orders enable row level security;
alter table public.products enable row level security;

drop policy if exists "Enable read access for authenticated users" on public.order_items;

create policy "Customers can read their own customer record"
  on public.customers for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Customers can read their own orders"
  on public.orders for select to authenticated
  using (exists (
    select 1 from public.customers c
    where c.id = orders.customer_id
      and c.user_id = (select auth.uid())
  ));

create policy "Customers can read items in their own orders"
  on public.order_items for select to authenticated
  using (exists (
    select 1
    from public.orders o
    join public.customers c on c.id = o.customer_id
    where o.id = order_items.order_id
      and c.user_id = (select auth.uid())
  ));

create policy "Authenticated users can read products"
  on public.products for select to authenticated
  using (true);

commit;
