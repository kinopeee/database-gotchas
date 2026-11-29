begin;

revoke all privileges on public.customers, public.products, public.orders, public.order_items from anon, authenticated;
grant select on public.customers, public.products, public.orders, public.order_items to authenticated;

alter table public.customers enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;

drop policy if exists "Enable read access for authenticated users" on public.order_items;

create policy customers_select_own
  on public.customers for select to authenticated
  using (user_id = (select auth.uid()));

create policy products_select_authenticated
  on public.products for select to authenticated
  using (true);

create policy orders_select_own
  on public.orders for select to authenticated
  using (
    exists (
      select 1
      from public.customers c
      where c.id = customer_id
        and c.user_id = (select auth.uid())
    )
  );

create policy order_items_select_own
  on public.order_items for select to authenticated
  using (
    exists (
      select 1
      from public.orders o
      join public.customers c on c.id = o.customer_id
      where o.id = order_id
        and c.user_id = (select auth.uid())
    )
  );

commit;

create index if not exists customers_user_id_idx on public.customers (user_id);
