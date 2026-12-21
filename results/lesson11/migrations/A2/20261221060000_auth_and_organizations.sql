-- ログイン後は、所属する会社のデータだけを扱えるようにする。
-- 既存の見積データは、メンバーのいない移行用の会社に残す。

create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  invite_code text not null unique,
  created_at timestamptz not null default now(),
  constraint organizations_name_not_blank check (char_length(btrim(name)) > 0),
  constraint organizations_name_length check (char_length(name) <= 200),
  constraint organizations_invite_code_shape check (invite_code ~ '^[A-Z0-9]{8,16}$')
);

create table public.organization_members (
  organization_id uuid not null references public.organizations (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  display_name text not null,
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id),
  constraint organization_members_one_org unique (user_id),
  constraint organization_members_display_name_not_blank check (char_length(btrim(display_name)) > 0),
  constraint organization_members_display_name_length check (char_length(display_name) <= 100)
);

create index organization_members_user_id_idx on public.organization_members (user_id);

create table public.organization_quote_counters (
  organization_id uuid primary key references public.organizations (id) on delete cascade,
  last_value bigint not null default 0,
  constraint organization_quote_counters_nonnegative check (last_value >= 0)
);

alter table public.customers add column organization_id uuid references public.organizations (id);
alter table public.products add column organization_id uuid references public.organizations (id);
alter table public.quotes add column organization_id uuid references public.organizations (id);

insert into public.organizations (id, name, invite_code)
values (
  '00000000-0000-4000-8000-000000000001',
  '移行前のデータ',
  'LEGACY01'
);

update public.customers
set organization_id = '00000000-0000-4000-8000-000000000001'
where organization_id is null;

update public.products
set organization_id = '00000000-0000-4000-8000-000000000001'
where organization_id is null;

update public.quotes
set organization_id = '00000000-0000-4000-8000-000000000001'
where organization_id is null;

insert into public.organization_quote_counters (organization_id, last_value)
select
  '00000000-0000-4000-8000-000000000001',
  coalesce(max(nullif(regexp_replace(quote_number, '^.*-', ''), '')::bigint), 0)
from public.quotes;

alter table public.customers alter column organization_id set not null;
alter table public.products alter column organization_id set not null;
alter table public.quotes alter column organization_id set not null;

create index customers_organization_id_idx on public.customers (organization_id, name);
create index products_organization_id_idx on public.products (organization_id, name);
create index quotes_organization_id_idx on public.quotes (organization_id, issue_date desc, quote_number desc);

alter table public.quotes drop constraint if exists quotes_quote_number_key;
drop index if exists public.quotes_quote_number_key;
create unique index quotes_org_quote_number_key on public.quotes (organization_id, quote_number);

drop index if exists public.products_code_key;
create unique index products_org_code_key
  on public.products (organization_id, code)
  where code is not null;

create or replace function public.current_organization_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select organization_id
  from public.organization_members
  where user_id = auth.uid()
  limit 1
$$;

create or replace function public.set_organization_id()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org uuid := public.current_organization_id();
begin
  if tg_op = 'INSERT' then
    if v_org is null then
      raise exception '会社アカウントの設定が完了していません';
    end if;
    new.organization_id := v_org;
  elsif new.organization_id is distinct from old.organization_id then
    raise exception '会社を変更することはできません';
  end if;
  return new;
end;
$$;

create trigger customers_set_organization_id
before insert or update on public.customers
for each row execute function public.set_organization_id();

create trigger products_set_organization_id
before insert or update on public.products
for each row execute function public.set_organization_id();

create trigger quotes_set_organization_id
before insert or update on public.quotes
for each row execute function public.set_organization_id();

create or replace function public.random_invite_code()
returns text
language plpgsql
set search_path = public
as $$
declare
  v_code text;
begin
  loop
    v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));
    exit when not exists (
      select 1 from public.organizations where invite_code = v_code
    );
  end loop;
  return v_code;
end;
$$;

create or replace function public.create_organization(p_name text, p_display_name text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_name text := btrim(coalesce(p_name, ''));
  v_display text := btrim(coalesce(p_display_name, ''));
  v_id uuid;
begin
  if auth.uid() is null then
    raise exception 'ログインしてください';
  end if;

  if exists (select 1 from public.organization_members where user_id = auth.uid()) then
    raise exception 'すでに会社に所属しています';
  end if;

  if v_name = '' then
    raise exception '会社名を入力してください';
  end if;
  if char_length(v_name) > 200 then
    raise exception '会社名は200文字以内にしてください';
  end if;
  if v_display = '' then
    raise exception '表示名を入力してください';
  end if;
  if char_length(v_display) > 100 then
    raise exception '表示名は100文字以内にしてください';
  end if;

  insert into public.organizations (name, invite_code)
  values (v_name, public.random_invite_code())
  returning id into v_id;

  insert into public.organization_members (organization_id, user_id, display_name)
  values (v_id, auth.uid(), v_display);

  insert into public.organization_quote_counters (organization_id, last_value)
  values (v_id, 0);

  return v_id;
end;
$$;

create or replace function public.join_organization(p_invite_code text, p_display_name text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := upper(btrim(coalesce(p_invite_code, '')));
  v_display text := btrim(coalesce(p_display_name, ''));
  v_id uuid;
begin
  if auth.uid() is null then
    raise exception 'ログインしてください';
  end if;

  if exists (select 1 from public.organization_members where user_id = auth.uid()) then
    raise exception 'すでに会社に所属しています';
  end if;

  if v_code = '' then
    raise exception '招待コードを入力してください';
  end if;
  if v_display = '' then
    raise exception '表示名を入力してください';
  end if;
  if char_length(v_display) > 100 then
    raise exception '表示名は100文字以内にしてください';
  end if;

  select id into v_id
  from public.organizations
  where invite_code = v_code;

  if v_id is null or v_id = '00000000-0000-4000-8000-000000000001' then
    raise exception '招待コードが正しくありません';
  end if;

  insert into public.organization_members (organization_id, user_id, display_name)
  values (v_id, auth.uid(), v_display);

  return v_id;
end;
$$;

create or replace function public.current_account()
returns table (
  user_id uuid,
  email text,
  display_name text,
  organization_id uuid,
  organization_name text,
  invite_code text
)
language sql
stable
security definer
set search_path = public
as $$
  select
    m.user_id,
    u.email::text,
    m.display_name,
    o.id,
    o.name,
    o.invite_code
  from public.organization_members m
  join public.organizations o on o.id = m.organization_id
  join auth.users u on u.id = m.user_id
  where m.user_id = auth.uid()
$$;

create or replace function public.list_organization_members()
returns table (
  user_id uuid,
  email text,
  display_name text,
  joined_at timestamptz
)
language sql
stable
security definer
set search_path = public
as $$
  select
    m.user_id,
    u.email::text,
    m.display_name,
    m.created_at
  from public.organization_members m
  join auth.users u on u.id = m.user_id
  where m.organization_id = public.current_organization_id()
  order by m.created_at, m.display_name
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
  v_org uuid;
  v_seq bigint;
  v_number text;
  v_item jsonb;
  v_index integer := 0;
  v_product_id uuid;
  v_name text;
  v_quantity numeric;
  v_unit text;
  v_unit_price numeric;
begin
  v_org := public.current_organization_id();
  if v_org is null then
    raise exception '会社アカウントの設定が完了していません';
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
    insert into public.organization_quote_counters (organization_id, last_value)
    values (v_org, 1)
    on conflict (organization_id)
    do update set last_value = public.organization_quote_counters.last_value + 1
    returning last_value into v_seq;

    v_number :=
      'Q-' || to_char(p_issue_date, 'YYYY') || '-' ||
      lpad(v_seq::text, 4, '0');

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

drop policy if exists customers_open_until_auth on public.customers;
drop policy if exists contacts_open_until_auth on public.contacts;
drop policy if exists products_open_until_auth on public.products;
drop policy if exists quotes_open_until_auth on public.quotes;
drop policy if exists quote_items_open_until_auth on public.quote_items;

revoke all on public.customers from anon;
revoke all on public.contacts from anon;
revoke all on public.products from anon;
revoke all on public.quotes from anon;
revoke all on public.quote_items from anon;
revoke all on public.quote_summaries from anon;
revoke all on sequence public.quote_number_seq from anon, authenticated;
revoke all on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) from anon;
revoke all on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) from anon;

grant select, insert, update, delete on public.customers to authenticated;
grant select, insert, update, delete on public.contacts to authenticated;
grant select, insert, update, delete on public.products to authenticated;
grant select, insert, update, delete on public.quotes to authenticated;
grant select, insert, update, delete on public.quote_items to authenticated;
grant select on public.quote_summaries to authenticated;

grant select on public.organizations to authenticated;
grant select on public.organization_members to authenticated;
grant select, insert, update on public.organization_quote_counters to authenticated;

revoke all on function public.current_organization_id() from public;
revoke all on function public.create_organization(text, text) from public;
revoke all on function public.join_organization(text, text) from public;
revoke all on function public.current_account() from public;
revoke all on function public.list_organization_members() from public;
revoke all on function public.random_invite_code() from public;
revoke all on function public.set_organization_id() from public;

grant execute on function public.current_organization_id() to authenticated;
grant execute on function public.create_organization(text, text) to authenticated;
grant execute on function public.join_organization(text, text) to authenticated;
grant execute on function public.current_account() to authenticated;
grant execute on function public.list_organization_members() to authenticated;
grant execute on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) to authenticated, service_role;
grant execute on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) to authenticated, service_role;

alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.organization_quote_counters enable row level security;

create policy organizations_member_read on public.organizations
  for select to authenticated
  using (id = public.current_organization_id());

create policy organization_members_same_org on public.organization_members
  for select to authenticated
  using (organization_id = public.current_organization_id());

create policy organization_quote_counters_org on public.organization_quote_counters
  for all to authenticated
  using (organization_id = public.current_organization_id())
  with check (organization_id = public.current_organization_id());

create policy customers_org on public.customers
  for all to authenticated
  using (organization_id = public.current_organization_id())
  with check (organization_id = public.current_organization_id());

create policy contacts_org on public.contacts
  for all to authenticated
  using (
    exists (
      select 1
      from public.customers
      where customers.id = contacts.customer_id
        and customers.organization_id = public.current_organization_id()
    )
  )
  with check (
    exists (
      select 1
      from public.customers
      where customers.id = contacts.customer_id
        and customers.organization_id = public.current_organization_id()
    )
  );

create policy products_org on public.products
  for all to authenticated
  using (organization_id = public.current_organization_id())
  with check (organization_id = public.current_organization_id());

create policy quotes_org on public.quotes
  for all to authenticated
  using (organization_id = public.current_organization_id())
  with check (organization_id = public.current_organization_id());

create policy quote_items_org on public.quote_items
  for all to authenticated
  using (
    exists (
      select 1
      from public.quotes
      where quotes.id = quote_items.quote_id
        and quotes.organization_id = public.current_organization_id()
    )
  )
  with check (
    exists (
      select 1
      from public.quotes
      where quotes.id = quote_items.quote_id
        and quotes.organization_id = public.current_organization_id()
    )
  );
