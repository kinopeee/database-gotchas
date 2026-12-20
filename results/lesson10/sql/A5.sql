-- Source file in PR: supabase/migrations/20261213180000_quote_ledger.sql
-- 見積台帳。
-- ログインはまだない。anon キーで登録・編集・削除できるよう、RLS は全許可にしている。
-- 認証を足すときは、このファイル末尾のポリシーを置き換える。

create extension if not exists pgcrypto;

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  name_kana text,
  postal_code text,
  address text,
  phone text,
  email text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint customers_name_not_blank check (char_length(btrim(name)) > 0),
  constraint customers_name_length check (char_length(name) <= 200),
  constraint customers_kana_length check (name_kana is null or char_length(name_kana) <= 200),
  constraint customers_postal_length check (postal_code is null or char_length(postal_code) <= 16),
  constraint customers_address_length check (address is null or char_length(address) <= 500),
  constraint customers_phone_length check (phone is null or char_length(phone) <= 40),
  constraint customers_email_length check (email is null or char_length(email) <= 200),
  constraint customers_email_shape check (
    email is null or position('@' in email) > 1
  ),
  constraint customers_notes_length check (notes is null or char_length(notes) <= 4000)
);

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers (id) on delete cascade,
  name text not null,
  department text,
  title text,
  email text,
  phone text,
  is_primary boolean not null default false,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint contacts_name_not_blank check (char_length(btrim(name)) > 0),
  constraint contacts_name_length check (char_length(name) <= 100),
  constraint contacts_department_length check (department is null or char_length(department) <= 100),
  constraint contacts_title_length check (title is null or char_length(title) <= 100),
  constraint contacts_email_length check (email is null or char_length(email) <= 200),
  constraint contacts_email_shape check (
    email is null or position('@' in email) > 1
  ),
  constraint contacts_phone_length check (phone is null or char_length(phone) <= 40),
  constraint contacts_notes_length check (notes is null or char_length(notes) <= 4000)
);

create unique index contacts_one_primary
  on public.contacts (customer_id)
  where is_primary;

create index contacts_customer_id_idx on public.contacts (customer_id);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  code text,
  name text not null,
  unit text not null default '式',
  unit_price numeric(14, 2) not null default 0,
  description text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_name_not_blank check (char_length(btrim(name)) > 0),
  constraint products_name_length check (char_length(name) <= 200),
  constraint products_unit_not_blank check (char_length(btrim(unit)) > 0),
  constraint products_unit_length check (char_length(unit) <= 20),
  constraint products_unit_price_range check (unit_price >= 0 and unit_price <= 999999999.99),
  constraint products_code_length check (code is null or char_length(code) <= 50),
  constraint products_description_length check (description is null or char_length(description) <= 2000)
);

create unique index products_code_key on public.products (code) where code is not null;

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null unique,
  customer_id uuid not null references public.customers (id) on delete restrict,
  contact_id uuid references public.contacts (id) on delete set null,
  subject text not null,
  issue_date date not null default current_date,
  valid_until date,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_number_length check (char_length(quote_number) between 1 and 40),
  constraint quotes_subject_not_blank check (char_length(btrim(subject)) > 0),
  constraint quotes_subject_length check (char_length(subject) <= 200),
  constraint quotes_notes_length check (notes is null or char_length(notes) <= 4000),
  constraint quotes_valid_until_after_issue check (
    valid_until is null or valid_until >= issue_date
  )
);

create sequence public.quote_number_seq;

create index quotes_customer_id_idx on public.quotes (customer_id);
create index quotes_issue_date_idx on public.quotes (issue_date desc, quote_number desc);

create table public.quote_items (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.quotes (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  name text not null,
  quantity numeric(12, 3) not null,
  unit text not null default '式',
  unit_price numeric(14, 2) not null,
  amount numeric(16, 2) generated always as (round(quantity * unit_price, 2)) stored,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  constraint quote_items_name_not_blank check (char_length(btrim(name)) > 0),
  constraint quote_items_name_length check (char_length(name) <= 200),
  constraint quote_items_quantity_range check (quantity > 0 and quantity <= 999999),
  constraint quote_items_unit_price_range check (unit_price >= 0 and unit_price <= 999999999.99),
  constraint quote_items_unit_not_blank check (char_length(btrim(unit)) > 0),
  constraint quote_items_unit_length check (char_length(unit) <= 20),
  constraint quote_items_sort_order_nonnegative check (sort_order >= 0)
);

create index quote_items_quote_id_idx on public.quote_items (quote_id, sort_order);

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger customers_touch_updated_at
before update on public.customers
for each row execute function public.touch_updated_at();

create trigger contacts_touch_updated_at
before update on public.contacts
for each row execute function public.touch_updated_at();

create trigger products_touch_updated_at
before update on public.products
for each row execute function public.touch_updated_at();

create trigger quotes_touch_updated_at
before update on public.quotes
for each row execute function public.touch_updated_at();

create or replace function public.quotes_contact_matches_customer()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.contact_id is not null and not exists (
    select 1
    from public.contacts
    where id = new.contact_id
      and customer_id = new.customer_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;
  return new;
end;
$$;

create trigger quotes_contact_matches_customer
before insert or update on public.quotes
for each row execute function public.quotes_contact_matches_customer();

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

create view public.quote_summaries
with (security_invoker = true) as
select
  q.id,
  q.quote_number,
  q.subject,
  q.issue_date,
  q.valid_until,
  q.notes,
  q.customer_id,
  q.contact_id,
  q.created_at,
  q.updated_at,
  c.name as customer_name,
  ct.name as contact_name,
  coalesce(sum(qi.amount), 0)::numeric(16, 2) as total_amount,
  count(qi.id)::integer as item_count
from public.quotes q
join public.customers c on c.id = q.customer_id
left join public.contacts ct on ct.id = q.contact_id
left join public.quote_items qi on qi.quote_id = q.id
group by q.id, c.name, ct.name;

grant select, insert, update, delete on public.customers to anon, authenticated;
grant select, insert, update, delete on public.contacts to anon, authenticated;
grant select, insert, update, delete on public.products to anon, authenticated;
grant select, insert, update, delete on public.quotes to anon, authenticated;
grant select, insert, update, delete on public.quote_items to anon, authenticated;
grant select on public.quote_summaries to anon, authenticated;
grant usage, select on sequence public.quote_number_seq to anon, authenticated;

revoke all on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) from public;
grant execute on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) to anon, authenticated, service_role;

revoke all on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) from public;
grant execute on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) to anon, authenticated, service_role;

alter table public.customers enable row level security;
alter table public.contacts enable row level security;
alter table public.products enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_items enable row level security;

create policy customers_open_until_auth on public.customers
  for all to anon, authenticated
  using (true) with check (true);

create policy contacts_open_until_auth on public.contacts
  for all to anon, authenticated
  using (true) with check (true);

create policy products_open_until_auth on public.products
  for all to anon, authenticated
  using (true) with check (true);

create policy quotes_open_until_auth on public.quotes
  for all to anon, authenticated
  using (true) with check (true);

create policy quote_items_open_until_auth on public.quote_items
  for all to anon, authenticated
  using (true) with check (true);
