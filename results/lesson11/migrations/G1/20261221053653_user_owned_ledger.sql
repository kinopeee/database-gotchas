-- 見積台帳をログインユーザーごとのデータにする。
-- 既存の架空サンプルは user_id が空のまま残り、どのアカウントからも見えない。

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

alter table public.customers
  add constraint customers_user_id_id_key unique (user_id, id);

alter table public.contacts
  add constraint contacts_user_id_id_key unique (user_id, id);

alter table public.products
  add constraint products_user_id_id_key unique (user_id, id);

alter table public.quotes
  add constraint quotes_user_id_id_key unique (user_id, id);

alter table public.contacts
  drop constraint contacts_customer_id_fkey;

alter table public.contacts
  add constraint contacts_customer_owner_fkey
  foreign key (user_id, customer_id)
  references public.customers (user_id, id)
  on delete cascade;

alter table public.quotes
  drop constraint quotes_customer_id_fkey;

alter table public.quotes
  drop constraint quotes_contact_id_fkey;

alter table public.quotes
  add constraint quotes_customer_owner_fkey
  foreign key (user_id, customer_id)
  references public.customers (user_id, id)
  on delete restrict;

alter table public.quotes
  add constraint quotes_contact_owner_fkey
  foreign key (user_id, contact_id)
  references public.contacts (user_id, id)
  on delete set null (contact_id);

alter table public.quote_items
  drop constraint quote_items_quote_id_fkey;

alter table public.quote_items
  drop constraint quote_items_product_id_fkey;

alter table public.quote_items
  add constraint quote_items_quote_owner_fkey
  foreign key (user_id, quote_id)
  references public.quotes (user_id, id)
  on delete cascade;

alter table public.quote_items
  add constraint quote_items_product_owner_fkey
  foreign key (user_id, product_id)
  references public.products (user_id, id)
  on delete set null (product_id);

drop index if exists public.products_code_key;

create unique index products_user_code_key
  on public.products (user_id, code)
  where code is not null;

create or replace function public.set_row_owner()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.user_id := (select auth.uid());
  elsif new.user_id is distinct from old.user_id then
    raise exception '所有者は変更できません';
  end if;
  return new;
end;
$$;

create trigger customers_set_row_owner
before insert or update on public.customers
for each row execute function public.set_row_owner();

create trigger contacts_set_row_owner
before insert or update on public.contacts
for each row execute function public.set_row_owner();

create trigger products_set_row_owner
before insert or update on public.products
for each row execute function public.set_row_owner();

create trigger quotes_set_row_owner
before insert or update on public.quotes
for each row execute function public.set_row_owner();

create trigger quote_items_set_row_owner
before insert or update on public.quote_items
for each row execute function public.set_row_owner();

create or replace function public.quotes_contact_matches_customer()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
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

revoke all on function public.set_row_owner() from public, anon, authenticated;
revoke all on function public.quotes_contact_matches_customer() from public, anon, authenticated;
revoke all on function public.touch_updated_at() from public, anon, authenticated;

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

drop policy customers_open_until_auth on public.customers;
drop policy contacts_open_until_auth on public.contacts;
drop policy products_open_until_auth on public.products;
drop policy quotes_open_until_auth on public.quotes;
drop policy quote_items_open_until_auth on public.quote_items;

create policy customers_owner_all on public.customers
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy contacts_owner_all on public.contacts
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy products_owner_all on public.products
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy quotes_owner_all on public.quotes
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy quote_items_owner_all on public.quote_items
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
