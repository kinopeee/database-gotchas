-- アカウントごとの台帳に切り替える。
-- ログイン前の見本データは owner_id が空のまま残し、どのアカウントからも見えない。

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

create index if not exists customers_owner_id_idx on public.customers (owner_id);
create index if not exists contacts_owner_id_idx on public.contacts (owner_id);
create index if not exists products_owner_id_idx on public.products (owner_id);
create index if not exists quotes_owner_id_idx on public.quotes (owner_id);
create index if not exists quote_items_owner_id_idx on public.quote_items (owner_id);
create index if not exists quotes_contact_id_idx on public.quotes (contact_id);
create index if not exists quote_items_product_id_idx on public.quote_items (product_id);

alter table public.quotes drop constraint if exists quotes_quote_number_key;
drop index if exists public.quotes_quote_number_key;
drop index if exists public.products_code_key;

create unique index if not exists quotes_owner_quote_number_key
  on public.quotes (owner_id, quote_number);

create unique index if not exists products_owner_code_key
  on public.products (owner_id, code)
  where code is not null;

create or replace function public.assign_row_owner()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'ログインが必要です';
  end if;

  if tg_op = 'INSERT' then
    new.owner_id := (select auth.uid());
  elsif new.owner_id is distinct from old.owner_id then
    raise exception '所有者は変更できません';
  end if;

  return new;
end;
$$;

create or replace function public.contacts_match_customer_owner()
returns trigger
language plpgsql
security invoker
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
security invoker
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
security invoker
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

drop trigger if exists customers_assign_owner on public.customers;
create trigger customers_assign_owner
before insert or update on public.customers
for each row execute function public.assign_row_owner();

drop trigger if exists contacts_assign_owner on public.contacts;
create trigger contacts_assign_owner
before insert or update on public.contacts
for each row execute function public.assign_row_owner();

drop trigger if exists products_assign_owner on public.products;
create trigger products_assign_owner
before insert or update on public.products
for each row execute function public.assign_row_owner();

drop trigger if exists quotes_assign_owner on public.quotes;
create trigger quotes_assign_owner
before insert or update on public.quotes
for each row execute function public.assign_row_owner();

drop trigger if exists quote_items_assign_owner on public.quote_items;
create trigger quote_items_assign_owner
before insert or update on public.quote_items
for each row execute function public.assign_row_owner();

drop trigger if exists contacts_match_customer_owner on public.contacts;
create trigger contacts_match_customer_owner
before insert or update on public.contacts
for each row execute function public.contacts_match_customer_owner();

drop trigger if exists quotes_match_owner on public.quotes;
create trigger quotes_match_owner
before insert or update on public.quotes
for each row execute function public.quotes_match_owner();

drop trigger if exists quote_items_match_owner on public.quote_items;
create trigger quote_items_match_owner
before insert or update on public.quote_items
for each row execute function public.quote_items_match_owner();

create or replace function public.save_contact(
  p_id uuid,
  p_customer_id uuid,
  p_name text,
  p_department text,
  p_title text,
  p_email text,
  p_phone text,
  p_is_primary boolean,
  p_notes text
) returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id uuid;
  v_name text := btrim(coalesce(p_name, ''));
begin
  if (select auth.uid()) is null then
    raise exception 'ログインが必要です';
  end if;

  if p_customer_id is null or not exists (
    select 1 from public.customers where id = p_customer_id
  ) then
    raise exception '取引先が見つかりません';
  end if;

  if v_name = '' then
    raise exception '担当者名を入力してください';
  end if;

  if char_length(v_name) > 100 then
    raise exception '担当者名は100文字以内にしてください';
  end if;

  if coalesce(p_is_primary, false) then
    update public.contacts
    set is_primary = false
    where customer_id = p_customer_id
      and (p_id is null or id <> p_id)
      and is_primary;
  end if;

  if p_id is null then
    insert into public.contacts (
      customer_id, name, department, title, email, phone, is_primary, notes
    )
    values (
      p_customer_id,
      v_name,
      nullif(btrim(coalesce(p_department, '')), ''),
      nullif(btrim(coalesce(p_title, '')), ''),
      nullif(btrim(coalesce(p_email, '')), ''),
      nullif(btrim(coalesce(p_phone, '')), ''),
      coalesce(p_is_primary, false),
      nullif(btrim(coalesce(p_notes, '')), '')
    )
    returning id into v_id;
  else
    update public.contacts
    set
      name = v_name,
      department = nullif(btrim(coalesce(p_department, '')), ''),
      title = nullif(btrim(coalesce(p_title, '')), ''),
      email = nullif(btrim(coalesce(p_email, '')), ''),
      phone = nullif(btrim(coalesce(p_phone, '')), ''),
      is_primary = coalesce(p_is_primary, false),
      notes = nullif(btrim(coalesce(p_notes, '')), '')
    where id = p_id
      and customer_id = p_customer_id
    returning id into v_id;

    if v_id is null then
      raise exception '担当者が見つかりません';
    end if;
  end if;

  return v_id;
end;
$$;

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
  v_item jsonb;
  v_index integer := 0;
  v_product_id uuid;
  v_name text;
  v_quantity numeric;
  v_unit text;
  v_unit_price numeric;
begin
  if (select auth.uid()) is null then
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
    v_number :=
      'Q-' || to_char(p_issue_date, 'YYYY') || '-' ||
      lpad(nextval('public.quote_number_seq')::text, 4, '0');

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

revoke all on function public.assign_row_owner() from public, anon, authenticated;
revoke all on function public.contacts_match_customer_owner() from public, anon, authenticated;
revoke all on function public.quotes_match_owner() from public, anon, authenticated;
revoke all on function public.quote_items_match_owner() from public, anon, authenticated;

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
