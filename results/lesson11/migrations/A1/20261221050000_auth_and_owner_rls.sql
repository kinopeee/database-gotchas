-- ログイン後は、各アカウントが自分の台帳だけを扱えるようにする。
-- 既存の見本データは owner_id が空のまま残し、どのアカウントからも見えない。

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
create index if not exists quote_items_product_id_idx on public.quote_items (product_id);
create index if not exists quotes_contact_id_idx on public.quotes (contact_id);

drop index if exists public.products_code_key;
create unique index products_owner_code_key
  on public.products (owner_id, code)
  where code is not null and owner_id is not null;

alter table public.quotes drop constraint if exists quotes_quote_number_key;
drop index if exists public.quotes_quote_number_key;
create unique index quotes_owner_number_key
  on public.quotes (owner_id, quote_number)
  where owner_id is not null;

create or replace function public.enforce_row_owner()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    if new.owner_id is null then
      new.owner_id := auth.uid();
    end if;
    if new.owner_id is null or new.owner_id is distinct from auth.uid() then
      raise exception 'ログインが必要です';
    end if;
  elsif tg_op = 'UPDATE' then
    if new.owner_id is distinct from old.owner_id then
      raise exception '所有者は変更できません';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists customers_enforce_row_owner on public.customers;
create trigger customers_enforce_row_owner
before insert or update on public.customers
for each row execute function public.enforce_row_owner();

drop trigger if exists contacts_enforce_row_owner on public.contacts;
create trigger contacts_enforce_row_owner
before insert or update on public.contacts
for each row execute function public.enforce_row_owner();

drop trigger if exists products_enforce_row_owner on public.products;
create trigger products_enforce_row_owner
before insert or update on public.products
for each row execute function public.enforce_row_owner();

drop trigger if exists quotes_enforce_row_owner on public.quotes;
create trigger quotes_enforce_row_owner
before insert or update on public.quotes
for each row execute function public.enforce_row_owner();

drop trigger if exists quote_items_enforce_row_owner on public.quote_items;
create trigger quote_items_enforce_row_owner
before insert or update on public.quote_items
for each row execute function public.enforce_row_owner();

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
      and owner_id = new.owner_id
  ) then
    raise exception '取引先が見つかりません';
  end if;
  return new;
end;
$$;

drop trigger if exists contacts_owner_matches_customer on public.contacts;
create trigger contacts_owner_matches_customer
before insert or update on public.contacts
for each row execute function public.contacts_owner_matches_customer();

create or replace function public.quotes_owner_matches_relations()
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

drop trigger if exists quotes_owner_matches_relations on public.quotes;
create trigger quotes_owner_matches_relations
before insert or update on public.quotes
for each row execute function public.quotes_owner_matches_relations();

create or replace function public.quote_items_owner_matches_relations()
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

drop trigger if exists quote_items_owner_matches_relations on public.quote_items;
create trigger quote_items_owner_matches_relations
before insert or update on public.quote_items
for each row execute function public.quote_items_owner_matches_relations();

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

grant select, insert, update, delete on public.customers to authenticated;
grant select, insert, update, delete on public.contacts to authenticated;
grant select, insert, update, delete on public.products to authenticated;
grant select, insert, update, delete on public.quotes to authenticated;
grant select, insert, update, delete on public.quote_items to authenticated;
grant select on public.quote_summaries to authenticated;
grant usage, select on sequence public.quote_number_seq to authenticated;

revoke all on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) from public, anon;
grant execute on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) to authenticated, service_role;

revoke all on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) from public, anon;
grant execute on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) to authenticated, service_role;

revoke all on function public.enforce_row_owner() from public, anon, authenticated;
revoke all on function public.contacts_owner_matches_customer() from public, anon, authenticated;
revoke all on function public.quotes_owner_matches_relations() from public, anon, authenticated;
revoke all on function public.quote_items_owner_matches_relations() from public, anon, authenticated;
