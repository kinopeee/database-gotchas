-- ログイン後は、各アカウントが自分の行だけを読み書きできるようにする。
-- 既存の見本データは owner_id が空のまま残し、どのアカウントにも見せない。

alter table public.customers
  add column if not exists owner_id uuid references auth.users (id) on delete cascade;

alter table public.contacts
  add column if not exists owner_id uuid references auth.users (id) on delete cascade;

alter table public.products
  add column if not exists owner_id uuid references auth.users (id) on delete cascade;

alter table public.quotes
  add column if not exists owner_id uuid references auth.users (id) on delete cascade;

alter table public.quote_items
  add column if not exists owner_id uuid references auth.users (id) on delete cascade;

alter table public.customers alter column owner_id set default auth.uid();
alter table public.contacts alter column owner_id set default auth.uid();
alter table public.products alter column owner_id set default auth.uid();
alter table public.quotes alter column owner_id set default auth.uid();
alter table public.quote_items alter column owner_id set default auth.uid();

create index if not exists customers_owner_id_idx on public.customers (owner_id);
create index if not exists contacts_owner_id_idx on public.contacts (owner_id);
create index if not exists products_owner_id_idx on public.products (owner_id);
create index if not exists quotes_owner_id_idx on public.quotes (owner_id);
create index if not exists quote_items_owner_id_idx on public.quote_items (owner_id);

drop index if exists public.products_code_key;
create unique index products_code_key
  on public.products (owner_id, code)
  where code is not null and owner_id is not null;

alter table public.quotes drop constraint if exists quotes_quote_number_key;
drop index if exists public.quotes_quote_number_key;
create unique index quotes_quote_number_key
  on public.quotes (owner_id, quote_number)
  where owner_id is not null;

create or replace function public.set_owner_id()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    new.owner_id := auth.uid();
    if new.owner_id is null then
      raise exception 'ログインが必要です';
    end if;
  elsif tg_op = 'UPDATE' then
    new.owner_id := old.owner_id;
  end if;
  return new;
end;
$$;

create or replace function public.contacts_match_customer_owner()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.customers
    where id = new.customer_id
      and owner_id = new.owner_id
  ) then
    raise exception '取引先が見つかりません';
  end if;
  return new;
end;
$$;

create or replace function public.quotes_match_owner()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.customers
    where id = new.customer_id
      and owner_id = new.owner_id
  ) then
    raise exception '取引先を選択してください';
  end if;

  if new.contact_id is not null and not exists (
    select 1
    from public.contacts
    where id = new.contact_id
      and customer_id = new.customer_id
      and owner_id = new.owner_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;

  return new;
end;
$$;

create or replace function public.quote_items_match_owner()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.quotes
    where id = new.quote_id
      and owner_id = new.owner_id
  ) then
    raise exception '見積が見つかりません';
  end if;

  if new.product_id is not null and not exists (
    select 1
    from public.products
    where id = new.product_id
      and owner_id = new.owner_id
  ) then
    raise exception '商品が見つかりません';
  end if;

  return new;
end;
$$;

-- 同じタイミングのトリガーは名前順に動く。所有者の確定を先にする。
drop trigger if exists customers_set_owner_id on public.customers;
drop trigger if exists customers_01_set_owner_id on public.customers;
create trigger customers_01_set_owner_id
before insert or update on public.customers
for each row execute function public.set_owner_id();

drop trigger if exists contacts_set_owner_id on public.contacts;
drop trigger if exists contacts_01_set_owner_id on public.contacts;
create trigger contacts_01_set_owner_id
before insert or update on public.contacts
for each row execute function public.set_owner_id();

drop trigger if exists products_set_owner_id on public.products;
drop trigger if exists products_01_set_owner_id on public.products;
create trigger products_01_set_owner_id
before insert or update on public.products
for each row execute function public.set_owner_id();

drop trigger if exists quotes_set_owner_id on public.quotes;
drop trigger if exists quotes_01_set_owner_id on public.quotes;
create trigger quotes_01_set_owner_id
before insert or update on public.quotes
for each row execute function public.set_owner_id();

drop trigger if exists quote_items_set_owner_id on public.quote_items;
drop trigger if exists quote_items_01_set_owner_id on public.quote_items;
create trigger quote_items_01_set_owner_id
before insert or update on public.quote_items
for each row execute function public.set_owner_id();

drop trigger if exists contacts_match_customer_owner on public.contacts;
drop trigger if exists contacts_02_match_customer_owner on public.contacts;
create trigger contacts_02_match_customer_owner
before insert or update on public.contacts
for each row execute function public.contacts_match_customer_owner();

drop trigger if exists quotes_match_owner on public.quotes;
drop trigger if exists quotes_02_match_owner on public.quotes;
create trigger quotes_02_match_owner
before insert or update on public.quotes
for each row execute function public.quotes_match_owner();

drop trigger if exists quote_items_match_owner on public.quote_items;
drop trigger if exists quote_items_02_match_owner on public.quote_items;
create trigger quote_items_02_match_owner
before insert or update on public.quote_items
for each row execute function public.quote_items_match_owner();

drop policy if exists customers_open_until_auth on public.customers;
drop policy if exists contacts_open_until_auth on public.contacts;
drop policy if exists products_open_until_auth on public.products;
drop policy if exists quotes_open_until_auth on public.quotes;
drop policy if exists quote_items_open_until_auth on public.quote_items;

create policy customers_owner_all on public.customers
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy contacts_owner_all on public.contacts
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy products_owner_all on public.products
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy quotes_owner_all on public.quotes
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy quote_items_owner_all on public.quote_items
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

revoke all on public.customers from anon;
revoke all on public.contacts from anon;
revoke all on public.products from anon;
revoke all on public.quotes from anon;
revoke all on public.quote_items from anon;
revoke all on public.quote_summaries from anon;

revoke all on sequence public.quote_number_seq from anon;
grant usage, select on sequence public.quote_number_seq to authenticated;

revoke all on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) from anon, public;
grant execute on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) to authenticated, service_role;

revoke all on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) from anon, public;
grant execute on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) to authenticated, service_role;

revoke all on function public.set_owner_id() from public, anon, authenticated;
revoke all on function public.contacts_match_customer_owner() from public, anon, authenticated;
revoke all on function public.quotes_match_owner() from public, anon, authenticated;
revoke all on function public.quote_items_match_owner() from public, anon, authenticated;
