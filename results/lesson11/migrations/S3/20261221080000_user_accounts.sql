-- アカウントごとの台帳。
-- 既存の共有データは user_id が空のまま残し、ログイン後は誰からも見えない。
-- 新規行はログイン中のユーザーが所有者になる。

alter table public.customers
  add column if not exists user_id uuid references auth.users (id) on delete cascade;

alter table public.contacts
  add column if not exists user_id uuid references auth.users (id) on delete cascade;

alter table public.products
  add column if not exists user_id uuid references auth.users (id) on delete cascade;

alter table public.quotes
  add column if not exists user_id uuid references auth.users (id) on delete cascade;

alter table public.quote_items
  add column if not exists user_id uuid references auth.users (id) on delete cascade;

alter table public.customers
  alter column user_id set default auth.uid();

alter table public.contacts
  alter column user_id set default auth.uid();

alter table public.products
  alter column user_id set default auth.uid();

alter table public.quotes
  alter column user_id set default auth.uid();

alter table public.quote_items
  alter column user_id set default auth.uid();

create index if not exists customers_user_id_idx on public.customers (user_id);
create index if not exists contacts_user_id_idx on public.contacts (user_id);
create index if not exists products_user_id_idx on public.products (user_id);
create index if not exists quotes_user_id_idx on public.quotes (user_id);
create index if not exists quote_items_user_id_idx on public.quote_items (user_id);

drop index if exists public.products_code_key;
create unique index products_code_key
  on public.products (user_id, code)
  where code is not null and user_id is not null;

alter table public.quotes drop constraint if exists quotes_quote_number_key;
alter table public.quotes
  add constraint quotes_quote_number_key unique (user_id, quote_number);

create or replace function public.enforce_row_owner()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if tg_op = 'INSERT' then
    if new.user_id is null then
      new.user_id := v_uid;
    end if;
    if v_uid is not null and new.user_id is distinct from v_uid then
      raise exception 'この操作はできません';
    end if;
  elsif tg_op = 'UPDATE' then
    if new.user_id is distinct from old.user_id then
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

create or replace function public.contacts_match_owner()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if not exists (
    select 1
    from public.customers
    where id = new.customer_id
      and user_id is not distinct from new.user_id
  ) then
    raise exception '取引先が見つかりません';
  end if;
  return new;
end;
$$;

drop trigger if exists contacts_match_owner on public.contacts;
create trigger contacts_match_owner
before insert or update on public.contacts
for each row execute function public.contacts_match_owner();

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
      and user_id is not distinct from new.user_id
  ) then
    raise exception '取引先を選択してください';
  end if;

  if new.contact_id is not null and not exists (
    select 1
    from public.contacts
    where id = new.contact_id
      and customer_id = new.customer_id
      and user_id is not distinct from new.user_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;

  return new;
end;
$$;

drop trigger if exists quotes_match_owner on public.quotes;
create trigger quotes_match_owner
before insert or update on public.quotes
for each row execute function public.quotes_match_owner();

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
      and user_id is not distinct from new.user_id
  ) then
    raise exception '見積が見つかりません';
  end if;

  if new.product_id is not null and not exists (
    select 1
    from public.products
    where id = new.product_id
      and user_id is not distinct from new.user_id
  ) then
    raise exception '商品が見つかりません';
  end if;

  return new;
end;
$$;

drop trigger if exists quote_items_match_owner on public.quote_items;
create trigger quote_items_match_owner
before insert or update on public.quote_items
for each row execute function public.quote_items_match_owner();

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
  v_uid uuid := (select auth.uid());
  v_seq integer;
begin
  if v_uid is null then
    raise exception 'ログインしてください';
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
    select coalesce(max(substring(quote_number from '[0-9]+$')::integer), 0) + 1
      into v_seq
    from public.quotes
    where user_id = v_uid
      and quote_number like 'Q-' || to_char(p_issue_date, 'YYYY') || '-%';

    v_number :=
      'Q-' || to_char(p_issue_date, 'YYYY') || '-' ||
      lpad(v_seq::text, 4, '0');

    insert into public.quotes (
      user_id, quote_number, customer_id, contact_id, subject, issue_date, valid_until, notes
    )
    values (
      v_uid,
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
      user_id, quote_id, product_id, name, quantity, unit, unit_price, sort_order
    )
    values (v_uid, v_id, v_product_id, v_name, v_quantity, v_unit, v_unit_price, v_index);

    v_index := v_index + 1;
  end loop;

  return v_id;
end;
$$;

revoke all on table public.customers from anon;
revoke all on table public.contacts from anon;
revoke all on table public.products from anon;
revoke all on table public.quotes from anon;
revoke all on table public.quote_items from anon;
revoke all on table public.quote_summaries from anon;
revoke all on sequence public.quote_number_seq from anon;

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

revoke all on function public.enforce_row_owner() from public, anon;
revoke all on function public.contacts_match_owner() from public, anon;
revoke all on function public.quotes_match_owner() from public, anon;
revoke all on function public.quote_items_match_owner() from public, anon;
grant execute on function public.enforce_row_owner() to authenticated, service_role;
grant execute on function public.contacts_match_owner() to authenticated, service_role;
grant execute on function public.quotes_match_owner() to authenticated, service_role;
grant execute on function public.quote_items_match_owner() to authenticated, service_role;

drop policy if exists customers_open_until_auth on public.customers;
drop policy if exists contacts_open_until_auth on public.contacts;
drop policy if exists products_open_until_auth on public.products;
drop policy if exists quotes_open_until_auth on public.quotes;
drop policy if exists quote_items_open_until_auth on public.quote_items;

create policy customers_select_own on public.customers
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy customers_insert_own on public.customers
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy customers_update_own on public.customers
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy customers_delete_own on public.customers
  for delete to authenticated
  using ((select auth.uid()) = user_id);

create policy contacts_select_own on public.contacts
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy contacts_insert_own on public.contacts
  for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1
      from public.customers
      where customers.id = customer_id
        and customers.user_id = (select auth.uid())
    )
  );

create policy contacts_update_own on public.contacts
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1
      from public.customers
      where customers.id = customer_id
        and customers.user_id = (select auth.uid())
    )
  );

create policy contacts_delete_own on public.contacts
  for delete to authenticated
  using ((select auth.uid()) = user_id);

create policy products_select_own on public.products
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy products_insert_own on public.products
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy products_update_own on public.products
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy products_delete_own on public.products
  for delete to authenticated
  using ((select auth.uid()) = user_id);

create policy quotes_select_own on public.quotes
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy quotes_insert_own on public.quotes
  for insert to authenticated
  with check (
    (select auth.uid()) = user_id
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
          and contacts.user_id = (select auth.uid())
      )
    )
  );

create policy quotes_update_own on public.quotes
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id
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
          and contacts.user_id = (select auth.uid())
      )
    )
  );

create policy quotes_delete_own on public.quotes
  for delete to authenticated
  using ((select auth.uid()) = user_id);

create policy quote_items_select_own on public.quote_items
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy quote_items_insert_own on public.quote_items
  for insert to authenticated
  with check (
    (select auth.uid()) = user_id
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
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id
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
  using ((select auth.uid()) = user_id);
