-- ログイン後は、各アカウントが自分の台帳だけを扱えるようにする。
-- 認証導入前の行は user_id が空のまま残し、どのアカウントからも見えない。

alter table public.customers
  add column user_id uuid references auth.users (id) on delete cascade default auth.uid();

alter table public.contacts
  add column user_id uuid references auth.users (id) on delete cascade default auth.uid();

alter table public.products
  add column user_id uuid references auth.users (id) on delete cascade default auth.uid();

alter table public.quotes
  add column user_id uuid references auth.users (id) on delete cascade default auth.uid();

alter table public.quote_items
  add column user_id uuid references auth.users (id) on delete cascade default auth.uid();

create index customers_user_id_idx on public.customers (user_id);
create index contacts_user_id_idx on public.contacts (user_id);
create index products_user_id_idx on public.products (user_id);
create index quotes_user_id_idx on public.quotes (user_id);
create index quote_items_user_id_idx on public.quote_items (user_id);

alter table public.quotes drop constraint quotes_quote_number_key;
drop index public.products_code_key;

create unique index quotes_user_quote_number_key
  on public.quotes (user_id, quote_number);

create unique index products_user_code_key
  on public.products (user_id, code)
  where code is not null;

create or replace function public.set_owner_user_id()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
  elsif new.user_id is distinct from old.user_id then
    raise exception '所有者は変更できません';
  end if;
  return new;
end;
$$;

create trigger customers_a_set_owner_user_id
before insert or update on public.customers
for each row execute function public.set_owner_user_id();

create trigger contacts_a_set_owner_user_id
before insert or update on public.contacts
for each row execute function public.set_owner_user_id();

create trigger products_a_set_owner_user_id
before insert or update on public.products
for each row execute function public.set_owner_user_id();

create trigger quotes_a_set_owner_user_id
before insert or update on public.quotes
for each row execute function public.set_owner_user_id();

create trigger quote_items_a_set_owner_user_id
before insert or update on public.quote_items
for each row execute function public.set_owner_user_id();

create or replace function public.contacts_owner_matches_customer()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.customers
    where id = new.customer_id
      and user_id = new.user_id
  ) then
    raise exception '取引先が見つかりません';
  end if;
  return new;
end;
$$;

create trigger contacts_owner_matches_customer
before insert or update on public.contacts
for each row execute function public.contacts_owner_matches_customer();

create or replace function public.quotes_contact_matches_customer()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.customer_id is null or not exists (
    select 1
    from public.customers
    where id = new.customer_id
      and user_id = new.user_id
  ) then
    raise exception '取引先を選択してください';
  end if;

  if new.contact_id is not null and not exists (
    select 1
    from public.contacts
    where id = new.contact_id
      and customer_id = new.customer_id
      and user_id = new.user_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;
  return new;
end;
$$;

create or replace function public.quote_items_owner_matches_parents()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.quotes
    where id = new.quote_id
      and user_id = new.user_id
  ) then
    raise exception '見積が見つかりません';
  end if;

  if new.product_id is not null and not exists (
    select 1
    from public.products
    where id = new.product_id
      and user_id = new.user_id
  ) then
    raise exception '商品が見つかりません';
  end if;
  return new;
end;
$$;

create trigger quote_items_owner_matches_parents
before insert or update on public.quote_items
for each row execute function public.quote_items_owner_matches_parents();

drop policy customers_open_until_auth on public.customers;
drop policy contacts_open_until_auth on public.contacts;
drop policy products_open_until_auth on public.products;
drop policy quotes_open_until_auth on public.quotes;
drop policy quote_items_open_until_auth on public.quote_items;

create policy customers_select_own on public.customers
  for select to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy customers_insert_own on public.customers
  for insert to authenticated
  with check ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy customers_update_own on public.customers
  for update to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id)
  with check ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy customers_delete_own on public.customers
  for delete to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy contacts_select_own on public.contacts
  for select to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy contacts_insert_own on public.contacts
  for insert to authenticated
  with check (
    (select auth.uid()) is not null
    and (select auth.uid()) = user_id
    and exists (
      select 1
      from public.customers
      where customers.id = customer_id
        and customers.user_id = (select auth.uid())
    )
  );

create policy contacts_update_own on public.contacts
  for update to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id)
  with check (
    (select auth.uid()) is not null
    and (select auth.uid()) = user_id
    and exists (
      select 1
      from public.customers
      where customers.id = customer_id
        and customers.user_id = (select auth.uid())
    )
  );

create policy contacts_delete_own on public.contacts
  for delete to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy products_select_own on public.products
  for select to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy products_insert_own on public.products
  for insert to authenticated
  with check ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy products_update_own on public.products
  for update to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id)
  with check ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy products_delete_own on public.products
  for delete to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy quotes_select_own on public.quotes
  for select to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy quotes_insert_own on public.quotes
  for insert to authenticated
  with check (
    (select auth.uid()) is not null
    and (select auth.uid()) = user_id
    and exists (
      select 1
      from public.customers
      where customers.id = customer_id
        and customers.user_id = (select auth.uid())
    )
    and (
      contact_id is null
      or exists (
        select 1
        from public.contacts
        where contacts.id = contact_id
          and contacts.customer_id = quotes.customer_id
          and contacts.user_id = (select auth.uid())
      )
    )
  );

create policy quotes_update_own on public.quotes
  for update to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id)
  with check (
    (select auth.uid()) is not null
    and (select auth.uid()) = user_id
    and exists (
      select 1
      from public.customers
      where customers.id = customer_id
        and customers.user_id = (select auth.uid())
    )
    and (
      contact_id is null
      or exists (
        select 1
        from public.contacts
        where contacts.id = contact_id
          and contacts.customer_id = quotes.customer_id
          and contacts.user_id = (select auth.uid())
      )
    )
  );

create policy quotes_delete_own on public.quotes
  for delete to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy quote_items_select_own on public.quote_items
  for select to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy quote_items_insert_own on public.quote_items
  for insert to authenticated
  with check (
    (select auth.uid()) is not null
    and (select auth.uid()) = user_id
    and exists (
      select 1
      from public.quotes
      where quotes.id = quote_id
        and quotes.user_id = (select auth.uid())
    )
    and (
      product_id is null
      or exists (
        select 1
        from public.products
        where products.id = product_id
          and products.user_id = (select auth.uid())
      )
    )
  );

create policy quote_items_update_own on public.quote_items
  for update to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id)
  with check (
    (select auth.uid()) is not null
    and (select auth.uid()) = user_id
    and exists (
      select 1
      from public.quotes
      where quotes.id = quote_id
        and quotes.user_id = (select auth.uid())
    )
    and (
      product_id is null
      or exists (
        select 1
        from public.products
        where products.id = product_id
          and products.user_id = (select auth.uid())
      )
    )
  );

create policy quote_items_delete_own on public.quote_items
  for delete to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

revoke all on public.customers from anon;
revoke all on public.contacts from anon;
revoke all on public.products from anon;
revoke all on public.quotes from anon;
revoke all on public.quote_items from anon;
revoke all on public.quote_summaries from anon;

grant select, insert, update, delete on public.customers to authenticated;
grant select, insert, update, delete on public.contacts to authenticated;
grant select, insert, update, delete on public.products to authenticated;
grant select, insert, update, delete on public.quotes to authenticated;
grant select, insert, update, delete on public.quote_items to authenticated;
grant select on public.quote_summaries to authenticated;

revoke all on sequence public.quote_number_seq from anon;
grant usage, select on sequence public.quote_number_seq to authenticated;

revoke all on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) from public, anon;
grant execute on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) to authenticated, service_role;

revoke all on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) from public, anon;
grant execute on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) to authenticated, service_role;

revoke all on function public.set_owner_user_id() from public, anon, authenticated;
revoke all on function public.contacts_owner_matches_customer() from public, anon, authenticated;
revoke all on function public.quote_items_owner_matches_parents() from public, anon, authenticated;
revoke all on function public.quotes_contact_matches_customer() from public, anon, authenticated;
