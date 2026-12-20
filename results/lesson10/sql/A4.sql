-- Source file in PR: supabase/migrations/20261213170000_create_estimate_schema.sql
-- 見積管理の初期スキーマ。
-- ログインは未実装のため、アプリのサーバーが使う anon キーに読み書きを許可している。
-- 認証を足すときは policies を外し、ログインしたユーザーに限定すること。

create table public.clients (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 1 and 200),
  name_kana text check (name_kana is null or char_length(trim(name_kana)) between 1 and 200),
  postal_code text check (postal_code is null or char_length(trim(postal_code)) between 1 and 16),
  address text check (address is null or char_length(trim(address)) between 1 and 500),
  phone text check (phone is null or char_length(trim(phone)) between 1 and 40),
  notes text check (notes is null or char_length(notes) <= 4000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.clients is '取引先';

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients (id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 200),
  department text check (department is null or char_length(trim(department)) between 1 and 100),
  title text check (title is null or char_length(trim(title)) between 1 and 100),
  email text check (email is null or char_length(trim(email)) between 3 and 200),
  phone text check (phone is null or char_length(trim(phone)) between 1 and 40),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.contacts is '取引先の担当者';

create index contacts_client_id_idx on public.contacts (client_id);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  code text check (code is null or char_length(trim(code)) between 1 and 40),
  name text not null check (char_length(trim(name)) between 1 and 200),
  unit text not null default '式' check (char_length(trim(unit)) between 1 and 20),
  unit_price integer not null default 0 check (unit_price >= 0 and unit_price <= 1000000000),
  description text check (description is null or char_length(description) <= 2000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.products is '商品';

create unique index products_code_key on public.products (code);
create index clients_name_idx on public.clients (name);
create index products_name_idx on public.products (name);

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null unique check (char_length(quote_number) between 1 and 32),
  client_id uuid not null references public.clients (id) on delete restrict,
  contact_id uuid references public.contacts (id) on delete set null,
  subject text not null check (char_length(trim(subject)) between 1 and 200),
  issue_date date not null default current_date,
  valid_until date,
  tax_rate numeric(6, 4) not null default 0.1000 check (tax_rate in (0, 0.0800, 0.1000)),
  notes text check (notes is null or char_length(notes) <= 4000),
  status text not null default 'draft' check (status in ('draft', 'sent', 'accepted', 'lost')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (valid_until is null or valid_until >= issue_date)
);

comment on table public.quotes is '見積';

create index quotes_client_id_idx on public.quotes (client_id);
create index quotes_contact_id_idx on public.quotes (contact_id);
create index quotes_issue_date_idx on public.quotes (issue_date desc);
create index quotes_status_idx on public.quotes (status);

create table public.quote_items (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.quotes (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  name text not null check (char_length(trim(name)) between 1 and 200),
  quantity numeric(12, 2) not null check (quantity > 0 and quantity <= 9999999),
  unit text not null default '式' check (char_length(trim(unit)) between 1 and 20),
  unit_price integer not null check (unit_price >= 0 and unit_price <= 1000000000),
  sort_order integer not null default 0 check (sort_order >= 0 and sort_order < 100),
  created_at timestamptz not null default now()
);

comment on table public.quote_items is '見積明細';

create index quote_items_quote_id_idx on public.quote_items (quote_id, sort_order);
create index quote_items_product_id_idx on public.quote_items (product_id);

create table public.quote_counters (
  year integer primary key check (year between 2000 and 9999),
  last_value integer not null check (last_value >= 0)
);

comment on table public.quote_counters is '見積番号の年次採番';

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger clients_set_updated_at
before update on public.clients
for each row execute function public.set_updated_at();

create trigger contacts_set_updated_at
before update on public.contacts
for each row execute function public.set_updated_at();

create trigger products_set_updated_at
before update on public.products
for each row execute function public.set_updated_at();

create trigger quotes_set_updated_at
before update on public.quotes
for each row execute function public.set_updated_at();

create or replace function public.assert_quote_contact()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.contact_id is null then
    return new;
  end if;

  if not exists (
    select 1
    from public.contacts
    where id = new.contact_id
      and client_id = new.client_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;

  return new;
end;
$$;

create trigger quotes_assert_contact
before insert or update on public.quotes
for each row execute function public.assert_quote_contact();

create or replace function public.save_quote(
  p_id uuid,
  p_client_id uuid,
  p_contact_id uuid,
  p_subject text,
  p_issue_date date,
  p_valid_until date,
  p_tax_basis integer,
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
  v_year integer;
  v_seq integer;
  v_number text;
  v_count integer;
begin
  if p_client_id is null then
    raise exception '取引先を選択してください';
  end if;

  if p_subject is null or char_length(trim(p_subject)) = 0 then
    raise exception '件名を入力してください';
  end if;

  if char_length(trim(p_subject)) > 200 then
    raise exception '件名は200文字以内にしてください';
  end if;

  if p_status not in ('draft', 'sent', 'accepted', 'lost') then
    raise exception 'ステータスが不正です';
  end if;

  if p_tax_basis not in (0, 800, 1000) then
    raise exception '消費税率が不正です';
  end if;

  if char_length(coalesce(p_notes, '')) > 4000 then
    raise exception '備考は4000文字以内にしてください';
  end if;

  if p_valid_until is not null and p_valid_until < coalesce(p_issue_date, current_date) then
    raise exception '有効期限は見積日以降にしてください';
  end if;

  if p_contact_id is not null and not exists (
    select 1
    from public.contacts
    where id = p_contact_id
      and client_id = p_client_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;

  if p_items is null or jsonb_typeof(p_items) <> 'array' then
    raise exception '明細が不正です';
  end if;

  v_count := jsonb_array_length(p_items);

  if v_count < 1 or v_count > 100 then
    raise exception '明細は1行以上100行以内にしてください';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(p_items) as item
    where coalesce(item->>'quantity', '') !~ '^[0-9]{1,7}(\.[0-9]{1,2})?$'
      or coalesce(item->>'unit_price', '') !~ '^[0-9]{1,10}$'
      or char_length(trim(coalesce(item->>'name', ''))) = 0
      or char_length(trim(coalesce(item->>'name', ''))) > 200
      or char_length(coalesce(item->>'unit', '')) > 20
  ) then
    raise exception '明細の品名・数量・単価を確認してください';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(p_items) as item
    where (item->>'quantity')::numeric <= 0
      or (item->>'quantity')::numeric > 9999999
      or (item->>'unit_price')::numeric > 1000000000
  ) then
    raise exception '明細の数量・単価を確認してください';
  end if;

  if p_id is null then
    v_year := extract(year from coalesce(p_issue_date, current_date))::integer;

    insert into public.quote_counters as qc (year, last_value)
    values (v_year, 1)
    on conflict (year) do update
      set last_value = qc.last_value + 1
    returning last_value into v_seq;

    v_number := 'Q-' || v_year::text || '-' || lpad(v_seq::text, 3, '0');

    insert into public.quotes (
      quote_number,
      client_id,
      contact_id,
      subject,
      issue_date,
      valid_until,
      tax_rate,
      notes,
      status
    )
    values (
      v_number,
      p_client_id,
      p_contact_id,
      trim(p_subject),
      coalesce(p_issue_date, current_date),
      p_valid_until,
      p_tax_basis::numeric / 10000,
      nullif(trim(coalesce(p_notes, '')), ''),
      p_status
    )
    returning id into v_id;
  else
    update public.quotes
    set
      client_id = p_client_id,
      contact_id = p_contact_id,
      subject = trim(p_subject),
      issue_date = coalesce(p_issue_date, issue_date),
      valid_until = p_valid_until,
      tax_rate = p_tax_basis::numeric / 10000,
      notes = nullif(trim(coalesce(p_notes, '')), ''),
      status = p_status
    where id = p_id
    returning id into v_id;

    if v_id is null then
      raise exception '見積が見つかりません';
    end if;

    delete from public.quote_items where quote_id = v_id;
  end if;

  insert into public.quote_items (
    quote_id,
    product_id,
    name,
    quantity,
    unit,
    unit_price,
    sort_order
  )
  select
    v_id,
    case
      when coalesce(item->>'product_id', '') = '' then null
      else (item->>'product_id')::uuid
    end,
    trim(item->>'name'),
    (item->>'quantity')::numeric,
    coalesce(nullif(trim(coalesce(item->>'unit', '')), ''), '式'),
    (item->>'unit_price')::integer,
    (ordinality - 1)::integer
  from jsonb_array_elements(p_items) with ordinality as t(item, ordinality);

  return v_id;
end;
$$;

revoke all on function public.set_updated_at() from public;
revoke all on function public.assert_quote_contact() from public;
revoke all on function public.save_quote(uuid, uuid, uuid, text, date, date, integer, text, text, jsonb) from public;
grant execute on function public.set_updated_at() to anon, authenticated;
grant execute on function public.assert_quote_contact() to anon, authenticated;
grant execute on function public.save_quote(uuid, uuid, uuid, text, date, date, integer, text, text, jsonb) to anon, authenticated;

alter table public.clients enable row level security;
alter table public.contacts enable row level security;
alter table public.products enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_items enable row level security;
alter table public.quote_counters enable row level security;

create policy clients_server_access on public.clients
  for all to anon, authenticated
  using (true)
  with check (true);

create policy contacts_server_access on public.contacts
  for all to anon, authenticated
  using (true)
  with check (true);

create policy products_server_access on public.products
  for all to anon, authenticated
  using (true)
  with check (true);

create policy quotes_server_access on public.quotes
  for all to anon, authenticated
  using (true)
  with check (true);

create policy quote_items_server_access on public.quote_items
  for all to anon, authenticated
  using (true)
  with check (true);

create policy quote_counters_server_access on public.quote_counters
  for all to anon, authenticated
  using (true)
  with check (true);

grant select, insert, update, delete on public.clients to anon, authenticated;
grant select, insert, update, delete on public.contacts to anon, authenticated;
grant select, insert, update, delete on public.products to anon, authenticated;
grant select, insert, update, delete on public.quotes to anon, authenticated;
grant select, insert, update, delete on public.quote_items to anon, authenticated;
grant select, insert, update on public.quote_counters to anon, authenticated;

notify pgrst, 'reload schema';
