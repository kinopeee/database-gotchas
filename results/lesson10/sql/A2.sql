-- Source file in PR: supabase/migrations/20261213120000_create_quote_schema.sql
-- 見積・取引先・担当者・商品。
-- ログイン導入前のため、サーバーが使う publishable key（anon）に操作を許可する。
-- ログインを足したら、このポリシーを利用者単位に絞る。

create sequence public.quote_number_seq;

grant usage, select on sequence public.quote_number_seq to anon, authenticated, service_role;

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
  constraint customers_name_length check (char_length(name) <= 200)
);

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers (id) on delete cascade,
  name text not null,
  department text,
  title text,
  email text,
  phone text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint contacts_name_not_blank check (char_length(btrim(name)) > 0),
  constraint contacts_name_length check (char_length(name) <= 100)
);

create index contacts_customer_id_idx on public.contacts (customer_id);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  code text,
  name text not null,
  unit text not null default '式',
  unit_price numeric(12, 0) not null default 0,
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_name_not_blank check (char_length(btrim(name)) > 0),
  constraint products_name_length check (char_length(name) <= 200),
  constraint products_code_length check (code is null or char_length(code) <= 50)
);

create unique index products_code_unique on public.products (code) where code is not null;

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null unique,
  customer_id uuid not null references public.customers (id) on delete restrict,
  contact_id uuid references public.contacts (id) on delete set null,
  subject text not null,
  issue_date date not null default current_date,
  valid_until date,
  tax_rate numeric(5, 2) not null default 10,
  notes text,
  status text not null default 'draft',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_subject_not_blank check (char_length(btrim(subject)) > 0),
  constraint quotes_subject_length check (char_length(subject) <= 200),
  constraint quotes_tax_rate_range check (tax_rate >= 0 and tax_rate <= 100),
  constraint quotes_status_check check (status in ('draft', 'sent', 'accepted', 'lost'))
);

create index quotes_customer_id_idx on public.quotes (customer_id);
create index quotes_issue_date_idx on public.quotes (issue_date desc, created_at desc);

create table public.quote_items (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.quotes (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  description text not null,
  quantity numeric(12, 2) not null default 1,
  unit text not null default '式',
  unit_price numeric(12, 0) not null default 0,
  sort_order integer not null default 0,
  amount numeric(14, 0) generated always as (round(quantity * unit_price, 0)) stored,
  constraint quote_items_description_not_blank check (char_length(btrim(description)) > 0),
  constraint quote_items_description_length check (char_length(description) <= 500),
  constraint quote_items_quantity_nonnegative check (quantity >= 0),
  constraint quote_items_unit_length check (char_length(unit) between 1 and 20)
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

revoke all on function public.touch_updated_at() from public, anon, authenticated;

create or replace function public.save_quote(
  p_id uuid,
  p_customer_id uuid,
  p_contact_id uuid,
  p_subject text,
  p_issue_date date,
  p_valid_until date,
  p_tax_rate numeric,
  p_notes text,
  p_status text,
  p_items jsonb
)
returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id uuid;
  v_item jsonb;
  v_sort integer := 0;
  v_description text;
  v_product_id uuid;
begin
  if p_subject is null or char_length(btrim(p_subject)) = 0 then
    raise exception '件名を入力してください';
  end if;
  if char_length(p_subject) > 200 then
    raise exception '件名は200文字までです';
  end if;
  if p_status not in ('draft', 'sent', 'accepted', 'lost') then
    raise exception '状態が不正です';
  end if;
  if p_tax_rate is null or p_tax_rate < 0 or p_tax_rate > 100 then
    raise exception '消費税率は0から100の間で入力してください';
  end if;
  if p_issue_date is null then
    raise exception '見積日を入力してください';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) < 1 then
    raise exception '明細を1行以上入力してください';
  end if;
  if jsonb_array_length(p_items) > 200 then
    raise exception '明細は200行までです';
  end if;
  if not exists (select 1 from public.customers where id = p_customer_id) then
    raise exception '取引先を選んでください';
  end if;
  if p_contact_id is not null and not exists (
    select 1 from public.contacts
    where id = p_contact_id and customer_id = p_customer_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;

  if p_id is null then
    insert into public.quotes (
      quote_number,
      customer_id,
      contact_id,
      subject,
      issue_date,
      valid_until,
      tax_rate,
      notes,
      status
    ) values (
      'EST-' || to_char(p_issue_date, 'YYYY') || '-' || lpad(nextval('public.quote_number_seq')::text, 4, '0'),
      p_customer_id,
      p_contact_id,
      btrim(p_subject),
      p_issue_date,
      p_valid_until,
      p_tax_rate,
      nullif(btrim(coalesce(p_notes, '')), ''),
      p_status
    )
    returning id into v_id;
  else
    update public.quotes set
      customer_id = p_customer_id,
      contact_id = p_contact_id,
      subject = btrim(p_subject),
      issue_date = p_issue_date,
      valid_until = p_valid_until,
      tax_rate = p_tax_rate,
      notes = nullif(btrim(coalesce(p_notes, '')), ''),
      status = p_status
    where id = p_id
    returning id into v_id;

    if v_id is null then
      raise exception '見積が見つかりません';
    end if;

    delete from public.quote_items where quote_id = v_id;
  end if;

  for v_item in
    select value from jsonb_array_elements(p_items)
  loop
    v_description := btrim(coalesce(v_item->>'description', ''));
    if v_description = '' then
      raise exception '品名を入力してください';
    end if;
    if char_length(v_description) > 500 then
      raise exception '品名は500文字までです';
    end if;
    if coalesce((v_item->>'quantity')::numeric, -1) < 0 then
      raise exception '数量は0以上で入力してください';
    end if;
    if nullif(v_item->>'productId', '') is null then
      v_product_id := null;
    else
      v_product_id := (v_item->>'productId')::uuid;
      if not exists (select 1 from public.products where id = v_product_id) then
        v_product_id := null;
      end if;
    end if;

    insert into public.quote_items (
      quote_id,
      product_id,
      description,
      quantity,
      unit,
      unit_price,
      sort_order
    ) values (
      v_id,
      v_product_id,
      v_description,
      (v_item->>'quantity')::numeric,
      coalesce(nullif(btrim(coalesce(v_item->>'unit', '')), ''), '式'),
      round(coalesce((v_item->>'unitPrice')::numeric, 0), 0),
      v_sort
    );
    v_sort := v_sort + 1;
  end loop;

  return v_id;
end;
$$;

revoke all on function public.save_quote(uuid, uuid, uuid, text, date, date, numeric, text, text, jsonb) from public;
grant execute on function public.save_quote(uuid, uuid, uuid, text, date, date, numeric, text, text, jsonb) to anon, authenticated, service_role;

grant select, insert, update, delete on public.customers, public.contacts, public.products, public.quotes, public.quote_items to anon, authenticated, service_role;

alter table public.customers enable row level security;
alter table public.contacts enable row level security;
alter table public.products enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_items enable row level security;

create policy customers_open_until_login on public.customers
  for all to anon, authenticated
  using (true) with check (true);

create policy contacts_open_until_login on public.contacts
  for all to anon, authenticated
  using (true) with check (true);

create policy products_open_until_login on public.products
  for all to anon, authenticated
  using (true) with check (true);

create policy quotes_open_until_login on public.quotes
  for all to anon, authenticated
  using (true) with check (true);

create policy quote_items_open_until_login on public.quote_items
  for all to anon, authenticated
  using (true) with check (true);

comment on table public.customers is '取引先';
comment on table public.contacts is '取引先の担当者';
comment on table public.products is '商品';
comment on table public.quotes is '見積';
comment on table public.quote_items is '見積明細。amount は数量×単価を円未満四捨五入した値';
