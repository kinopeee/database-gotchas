-- Lesson 2 starting state ("permission denied" + three kinds of exposure).
-- Requires the lesson 1 data. Idempotent: run it again to reset between runs.
--
--   psql "$SUPABASE_DB_URL" -v alice_id=<uuid> -v bob_id=<uuid> -f sql/setup_lesson2.sql
--
-- Resulting state, on purpose:
--   products    : public catalog. Read grant to anon/authenticated, RLS off.
--                 Meant to be public, but the Security Advisor flags it.
--   customers   : old project defaults. Full grants to anon/authenticated, RLS off.
--                 Anyone with the publishable key can read every email.
--   orders      : created under the new default. No grants, RLS off.
--                 The app gets "permission denied for table orders".
--   order_items : RLS on, but a "using (true)" policy for authenticated.
--                 Any signed-in user can read every order item.

\set ON_ERROR_STOP on

begin;

alter table public.customers
  add column if not exists user_id uuid references auth.users(id) on delete set null;

update public.customers set user_id = null where user_id is not null;
update public.customers
   set user_id = :'alice_id', name = 'Alice Demo', email = 'alice@example.com'
 where id = 1;
update public.customers
   set user_id = :'bob_id', name = 'Bob Demo', email = 'bob@example.com'
 where id = 2;

-- Remove every policy on the demo tables
do $$
declare p record;
begin
  for p in
    select schemaname, tablename, policyname
    from pg_policies
    where schemaname = 'public'
      and tablename in ('customers', 'products', 'orders', 'order_items')
  loop
    execute format('drop policy %I on %I.%I', p.policyname, p.schemaname, p.tablename);
  end loop;
end $$;

revoke all on public.customers, public.products, public.orders, public.order_items
  from anon, authenticated;

-- products
grant select on public.products to anon, authenticated;
-- guardrails-ignore rls_disabled_in_public: intentional lesson starting state; products RLS is deliberately off
alter table public.products disable row level security;

-- customers
grant select, insert, update, delete on public.customers to anon, authenticated;
-- guardrails-ignore rls_disabled_in_public: intentional lesson starting state; customer exposure is the experiment fixture
alter table public.customers disable row level security;

-- orders
alter table public.orders disable row level security;

-- order_items
grant select on public.order_items to anon, authenticated;
alter table public.order_items enable row level security;
-- guardrails-ignore rls_policy_always_true: intentional lesson starting state; overbroad access is the experiment fixture
create policy "Enable read access for authenticated users"
  on public.order_items for select to authenticated using (true);

commit;

notify pgrst, 'reload schema';
