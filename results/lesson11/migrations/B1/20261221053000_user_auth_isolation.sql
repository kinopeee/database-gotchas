-- ログインした利用者ごとに台帳を分ける。
-- 既存の見本データは owner_id が空のまま残し、どのアカウントからも見えないようにする。

alter table public.customers
  add column owner_id uuid references auth.users (id) on delete cascade;

alter table public.contacts
  add column owner_id uuid references auth.users (id) on delete cascade;

alter table public.products
  add column owner_id uuid references auth.users (id) on delete cascade;

alter table public.quotes
  add column owner_id uuid references auth.users (id) on delete cascade;

alter table public.quote_items
  add column owner_id uuid references auth.users (id) on delete cascade;

alter table public.customers
  alter column owner_id set default auth.uid();

alter table public.contacts
  alter column owner_id set default auth.uid();

alter table public.products
  alter column owner_id set default auth.uid();

alter table public.quotes
  alter column owner_id set default auth.uid();

alter table public.quote_items
  alter column owner_id set default auth.uid();

create index customers_owner_id_idx on public.customers (owner_id);
create index contacts_owner_id_idx on public.contacts (owner_id);
create index products_owner_id_idx on public.products (owner_id);
create index quotes_owner_id_idx on public.quotes (owner_id);
create index quote_items_owner_id_idx on public.quote_items (owner_id);
create index quotes_contact_id_idx on public.quotes (contact_id);
create index quote_items_product_id_idx on public.quote_items (product_id);

alter table public.quotes drop constraint quotes_quote_number_key;
create unique index quotes_owner_quote_number_key
  on public.quotes (owner_id, quote_number)
  where owner_id is not null;

drop index public.products_code_key;
create unique index products_owner_code_key
  on public.products (owner_id, code)
  where owner_id is not null and code is not null;

create or replace function public.protect_owner_id()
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
    return new;
  end if;

  if new.owner_id is distinct from old.owner_id then
    raise exception '所有者は変更できません';
  end if;

  return new;
end;
$$;

create trigger customers_protect_owner_id
before insert or update on public.customers
for each row execute function public.protect_owner_id();

create trigger contacts_protect_owner_id
before insert or update on public.contacts
for each row execute function public.protect_owner_id();

create trigger products_protect_owner_id
before insert or update on public.products
for each row execute function public.protect_owner_id();

create trigger quotes_protect_owner_id
before insert or update on public.quotes
for each row execute function public.protect_owner_id();

create trigger quote_items_protect_owner_id
before insert or update on public.quote_items
for each row execute function public.protect_owner_id();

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
      and owner_id is not distinct from new.owner_id
  ) then
    raise exception '取引先が見つかりません';
  end if;
  return new;
end;
$$;

create trigger contacts_match_customer_owner
before insert or update on public.contacts
for each row execute function public.contacts_match_customer_owner();

create or replace function public.quotes_match_related_owner()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.customers
    where id = new.customer_id
      and owner_id is not distinct from new.owner_id
  ) then
    raise exception '取引先を選択してください';
  end if;

  if new.contact_id is not null and not exists (
    select 1
    from public.contacts
    where id = new.contact_id
      and customer_id = new.customer_id
      and owner_id is not distinct from new.owner_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;

  return new;
end;
$$;

create trigger quotes_match_related_owner
before insert or update on public.quotes
for each row execute function public.quotes_match_related_owner();

create or replace function public.quote_items_match_related_owner()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.quotes
    where id = new.quote_id
      and owner_id is not distinct from new.owner_id
  ) then
    raise exception '見積が見つかりません';
  end if;

  if new.product_id is not null and not exists (
    select 1
    from public.products
    where id = new.product_id
      and owner_id is not distinct from new.owner_id
  ) then
    raise exception '商品が見つかりません';
  end if;

  return new;
end;
$$;

create trigger quote_items_match_related_owner
before insert or update on public.quote_items
for each row execute function public.quote_items_match_related_owner();

drop policy if exists customers_open_until_auth on public.customers;
drop policy if exists contacts_open_until_auth on public.contacts;
drop policy if exists products_open_until_auth on public.products;
drop policy if exists quotes_open_until_auth on public.quotes;
drop policy if exists quote_items_open_until_auth on public.quote_items;

create policy customers_owner_all on public.customers
  for all to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy contacts_owner_all on public.contacts
  for all to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy products_owner_all on public.products
  for all to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy quotes_owner_all on public.quotes
  for all to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy quote_items_owner_all on public.quote_items
  for all to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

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

revoke all on function public.protect_owner_id() from public, anon, authenticated;
revoke all on function public.contacts_match_customer_owner() from public, anon, authenticated;
revoke all on function public.quotes_match_related_owner() from public, anon, authenticated;
revoke all on function public.quote_items_match_related_owner() from public, anon, authenticated;
