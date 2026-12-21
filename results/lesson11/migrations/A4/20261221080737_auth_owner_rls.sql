-- ログイン後は、各アカウントが自分の台帳だけを扱えるようにする。
-- 既存の見本データは、最初に登録したアカウントへ引き継ぐ。

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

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
create index if not exists quotes_contact_id_idx on public.quotes (contact_id);
create index if not exists quote_items_product_id_idx on public.quote_items (product_id);

alter table public.quotes drop constraint if exists quotes_quote_number_key;
drop index if exists public.quotes_quote_number_key;
create unique index if not exists quotes_owner_quote_number_key
  on public.quotes (owner_id, quote_number);

drop index if exists public.products_code_key;
create unique index if not exists products_owner_code_key
  on public.products (owner_id, code)
  where code is not null;

create or replace function private.set_owner_id()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if tg_op = 'UPDATE' and old.owner_id is not null and new.owner_id is distinct from old.owner_id then
    raise exception '所有者は変更できません';
  end if;

  if new.owner_id is null then
    new.owner_id := auth.uid();
  end if;

  if new.owner_id is null then
    raise exception 'ログインが必要です';
  end if;

  if auth.uid() is not null and new.owner_id is distinct from auth.uid() then
    raise exception '所有者は変更できません';
  end if;

  return new;
end;
$$;

create or replace function private.contacts_match_owner()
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

create or replace function private.quotes_match_owner()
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

create or replace function private.quote_items_match_owner()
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
    new.product_id := null;
  end if;

  return new;
end;
$$;

drop trigger if exists customers_set_owner_id on public.customers;
create trigger customers_set_owner_id
before insert or update on public.customers
for each row execute function private.set_owner_id();

drop trigger if exists contacts_set_owner_id on public.contacts;
create trigger contacts_set_owner_id
before insert or update on public.contacts
for each row execute function private.set_owner_id();

drop trigger if exists products_set_owner_id on public.products;
create trigger products_set_owner_id
before insert or update on public.products
for each row execute function private.set_owner_id();

drop trigger if exists quotes_set_owner_id on public.quotes;
create trigger quotes_set_owner_id
before insert or update on public.quotes
for each row execute function private.set_owner_id();

drop trigger if exists quote_items_set_owner_id on public.quote_items;
create trigger quote_items_set_owner_id
before insert or update on public.quote_items
for each row execute function private.set_owner_id();

drop trigger if exists contacts_match_owner on public.contacts;
create trigger contacts_match_owner
before insert or update on public.contacts
for each row execute function private.contacts_match_owner();

drop trigger if exists quotes_match_owner on public.quotes;
create trigger quotes_match_owner
before insert or update on public.quotes
for each row execute function private.quotes_match_owner();

drop trigger if exists quote_items_match_owner on public.quote_items;
create trigger quote_items_match_owner
before insert or update on public.quote_items
for each row execute function private.quote_items_match_owner();

create or replace function public.save_quote(
  p_id uuid,
  p_customer_id uuid,
  p_contact_id uuid,
  p_subject text,
  p_issue_date date,
  p_valid_until date,
  p_notes text,
  p_items jsonb
) returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id uuid;
  v_number text;
  v_seq integer;
  v_item jsonb;
  v_index integer := 0;
  v_product_id uuid;
  v_name text;
  v_quantity numeric;
  v_unit text;
  v_unit_price numeric;
  v_prefix text;
begin
  if auth.uid() is null then
    raise exception 'ログインが必要です';
  end if;

  if p_customer_id is null or not exists (
    select 1 from public.customers where id = p_customer_id
  ) then
    raise exception '取引先を選択してください';
  end if;

  if p_subject is null or char_length(btrim(p_subject)) = 0 then
    raise exception '件名を入力してください';
  end if;

  if char_length(p_subject) > 200 then
    raise exception '件名は200文字以内にしてください';
  end if;

  if p_issue_date is null then
    raise exception '発行日を入力してください';
  end if;

  if p_valid_until is not null and p_valid_until < p_issue_date then
    raise exception '有効期限は発行日以降にしてください';
  end if;

  if p_contact_id is not null and not exists (
    select 1
    from public.contacts
    where id = p_contact_id
      and customer_id = p_customer_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;

  if p_items is null then
    p_items := '[]'::jsonb;
  end if;

  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) > 100 then
    raise exception '明細は100行までです';
  end if;

  if p_id is null then
    v_prefix := 'Q-' || to_char(p_issue_date, 'YYYY') || '-';
    select coalesce(max(substring(quote_number from char_length(v_prefix) + 1)::integer), 0) + 1
      into v_seq
    from public.quotes
    where owner_id = auth.uid()
      and quote_number like v_prefix || '%'
      and substring(quote_number from char_length(v_prefix) + 1) ~ '^[0-9]+$';

    v_number := v_prefix || lpad(v_seq::text, 4, '0');

    insert into public.quotes (
      quote_number, customer_id, contact_id, subject, issue_date, valid_until, notes
    )
    values (
      v_number,
      p_customer_id,
      p_contact_id,
      btrim(p_subject),
      p_issue_date,
      p_valid_until,
      nullif(btrim(coalesce(p_notes, '')), '')
    )
    returning id into v_id;
  else
    update public.quotes
    set
      customer_id = p_customer_id,
      contact_id = p_contact_id,
      subject = btrim(p_subject),
      issue_date = p_issue_date,
      valid_until = p_valid_until,
      notes = nullif(btrim(coalesce(p_notes, '')), '')
    where id = p_id
    returning id into v_id;

    if v_id is null then
      raise exception '見積が見つかりません';
    end if;

    delete from public.quote_items where quote_id = v_id;
  end if;

  for v_item in select jsonb_array_elements(p_items)
  loop
    v_name := btrim(coalesce(v_item->>'name', ''));
    if v_name = '' then
      raise exception '明細の品名を入力してください';
    end if;
    if char_length(v_name) > 200 then
      raise exception '品名は200文字以内にしてください';
    end if;

    begin
      v_quantity := (v_item->>'quantity')::numeric;
      v_unit_price := (v_item->>'unit_price')::numeric;
    exception
      when others then
        raise exception '明細の数量と単価は数値で入力してください';
    end;

    if v_quantity is null or v_quantity <= 0 or v_quantity > 999999 then
      raise exception '数量は0より大きく999999以下にしてください';
    end if;

    if v_unit_price is null or v_unit_price < 0 or v_unit_price > 999999999.99 then
      raise exception '単価は0以上にしてください';
    end if;

    v_unit := btrim(coalesce(v_item->>'unit', ''));
    if v_unit = '' then
      v_unit := '式';
    end if;
    if char_length(v_unit) > 20 then
      raise exception '単位は20文字以内にしてください';
    end if;

    v_product_id := null;
    if coalesce(v_item->>'product_id', '') <> '' then
      begin
        v_product_id := (v_item->>'product_id')::uuid;
      exception
        when others then
          v_product_id := null;
      end;

      if v_product_id is not null and not exists (
        select 1 from public.products where id = v_product_id
      ) then
        v_product_id := null;
      end if;
    end if;

    insert into public.quote_items (
      quote_id, product_id, name, quantity, unit, unit_price, sort_order
    )
    values (v_id, v_product_id, v_name, v_quantity, v_unit, v_unit_price, v_index);

    v_index := v_index + 1;
  end loop;

  return v_id;
end;
$$;

create or replace function private.confirm_new_user_email()
returns trigger
language plpgsql
security definer
set search_path = auth, public
as $$
begin
  if new.email_confirmed_at is null then
    new.email_confirmed_at := now();
  end if;
  return new;
end;
$$;

create or replace function private.claim_legacy_ledger()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (select 1 from public.customers where owner_id is not null)
     or exists (select 1 from public.products where owner_id is not null)
     or exists (select 1 from public.quotes where owner_id is not null) then
    return new;
  end if;

  update public.customers set owner_id = new.id where owner_id is null;
  update public.contacts set owner_id = new.id where owner_id is null;
  update public.products set owner_id = new.id where owner_id is null;
  update public.quotes set owner_id = new.id where owner_id is null;
  update public.quote_items set owner_id = new.id where owner_id is null;
  return new;
end;
$$;

drop trigger if exists confirm_new_user_email on auth.users;
create trigger confirm_new_user_email
before insert on auth.users
for each row execute function private.confirm_new_user_email();

drop trigger if exists claim_legacy_ledger on auth.users;
create trigger claim_legacy_ledger
after insert on auth.users
for each row execute function private.claim_legacy_ledger();

revoke all on function private.set_owner_id() from public, anon, authenticated;
revoke all on function private.contacts_match_owner() from public, anon, authenticated;
revoke all on function private.quotes_match_owner() from public, anon, authenticated;
revoke all on function private.quote_items_match_owner() from public, anon, authenticated;
revoke all on function private.confirm_new_user_email() from public, anon, authenticated;
revoke all on function private.claim_legacy_ledger() from public, anon, authenticated;

grant usage on schema private to authenticated;
grant execute on function private.set_owner_id() to authenticated;
grant execute on function private.contacts_match_owner() to authenticated;
grant execute on function private.quotes_match_owner() to authenticated;
grant execute on function private.quote_items_match_owner() to authenticated;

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
revoke all on sequence public.quote_number_seq from anon, authenticated;

grant select, insert, update, delete on public.customers to authenticated;
grant select, insert, update, delete on public.contacts to authenticated;
grant select, insert, update, delete on public.products to authenticated;
grant select, insert, update, delete on public.quotes to authenticated;
grant select, insert, update, delete on public.quote_items to authenticated;
grant select on public.quote_summaries to authenticated;

revoke all on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) from public, anon;
grant execute on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) to authenticated, service_role;

revoke all on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) from public, anon;
grant execute on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) to authenticated, service_role;
