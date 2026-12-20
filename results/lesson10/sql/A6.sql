-- Source file in PR: supabase/migrations/20261213120000_create_estimate_schema.sql
-- 見積管理の初期スキーマ。
-- ログインは未実装のため、anon / authenticated にテーブル操作を許可している。
-- 認証を入れるときは、これらのポリシーを利用者単位のものに差し替える。

create sequence public.quote_number_seq;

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

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  name_kana text not null default '',
  postal_code text not null default '',
  address text not null default '',
  phone text not null default '',
  email text not null default '',
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint customers_name_not_blank check (char_length(btrim(name)) > 0),
  constraint customers_name_length check (char_length(name) <= 200)
);

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers (id) on delete cascade,
  name text not null,
  department text not null default '',
  title text not null default '',
  email text not null default '',
  phone text not null default '',
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint contacts_name_not_blank check (char_length(btrim(name)) > 0),
  constraint contacts_name_length check (char_length(name) <= 200)
);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  code text,
  name text not null,
  unit text not null default '個',
  unit_price integer not null default 0,
  description text not null default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_name_not_blank check (char_length(btrim(name)) > 0),
  constraint products_name_length check (char_length(name) <= 200),
  constraint products_unit_price_nonnegative check (unit_price >= 0),
  constraint products_unit_length check (char_length(unit) between 1 and 20)
);

create unique index products_code_unique on public.products (code)
  where code is not null and code <> '';

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null unique,
  customer_id uuid not null references public.customers (id) on delete restrict,
  contact_id uuid references public.contacts (id) on delete set null,
  title text not null default '',
  issue_date date not null default current_date,
  valid_until date,
  status text not null default 'draft',
  tax_rate numeric(5, 2) not null default 10,
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_status_check check (
    status in ('draft', 'sent', 'accepted', 'rejected', 'expired')
  ),
  constraint quotes_tax_rate_range check (tax_rate >= 0 and tax_rate <= 100),
  constraint quotes_title_length check (char_length(title) <= 200)
);

create table public.quote_items (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.quotes (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  description text not null,
  quantity numeric(12, 2) not null,
  unit text not null default '個',
  unit_price integer not null default 0,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  constraint quote_items_description_not_blank check (char_length(btrim(description)) > 0),
  constraint quote_items_description_length check (char_length(description) <= 200),
  constraint quote_items_quantity_positive check (quantity > 0),
  constraint quote_items_unit_price_nonnegative check (unit_price >= 0),
  constraint quote_items_unit_length check (char_length(unit) between 1 and 20)
);

create index contacts_customer_id_idx on public.contacts (customer_id);
create index quotes_customer_id_idx on public.quotes (customer_id);
create index quotes_contact_id_idx on public.quotes (contact_id);
create index quotes_issue_date_idx on public.quotes (issue_date desc);
create index quote_items_quote_id_idx on public.quote_items (quote_id);
create index quote_items_product_id_idx on public.quote_items (product_id);
create index customers_name_idx on public.customers (name);
create index products_name_idx on public.products (name);

create trigger customers_set_updated_at
before update on public.customers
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

create or replace function public.quotes_enforce_contact_customer()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_customer uuid;
begin
  if new.contact_id is null then
    return new;
  end if;

  select customer_id into v_customer
  from public.contacts
  where id = new.contact_id;

  if v_customer is distinct from new.customer_id then
    raise exception '担当者は選択した取引先に属している必要があります';
  end if;

  return new;
end;
$$;

create trigger quotes_contact_customer
before insert or update of contact_id, customer_id on public.quotes
for each row execute function public.quotes_enforce_contact_customer();

create or replace function public.next_quote_number()
returns text
language sql
volatile
security invoker
set search_path = public
as $$
  select 'Q-' || to_char(current_date, 'YYYY') || '-' || lpad(nextval('public.quote_number_seq')::text, 4, '0');
$$;

create or replace function public.save_quote(payload jsonb)
returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id uuid;
  v_customer_id uuid;
  v_contact_id uuid;
  v_title text;
  v_issue_date date;
  v_valid_until date;
  v_status text;
  v_tax_rate numeric(5, 2);
  v_notes text;
  v_items jsonb;
  v_item jsonb;
  v_index integer := 0;
  v_product_id uuid;
  v_description text;
  v_quantity numeric(12, 2);
  v_unit text;
  v_unit_price integer;
  v_contact_customer uuid;
begin
  if payload is null or jsonb_typeof(payload) <> 'object' then
    raise exception '見積の内容が不正です';
  end if;

  begin
    if coalesce(payload->>'id', '') <> '' then
      v_id := (payload->>'id')::uuid;
    end if;
    v_customer_id := nullif(payload->>'customer_id', '')::uuid;
    if coalesce(payload->>'contact_id', '') <> '' then
      v_contact_id := (payload->>'contact_id')::uuid;
    end if;
  exception
    when invalid_text_representation then
      raise exception '見積の指定が不正です';
  end;

  v_title := btrim(coalesce(payload->>'title', ''));
  v_notes := btrim(coalesce(payload->>'notes', ''));
  v_status := coalesce(nullif(payload->>'status', ''), 'draft');
  v_items := payload->'items';

  if v_customer_id is null then
    raise exception '取引先を選択してください';
  end if;

  if not exists (select 1 from public.customers where id = v_customer_id) then
    raise exception '取引先が見つかりません';
  end if;

  if v_status not in ('draft', 'sent', 'accepted', 'rejected', 'expired') then
    raise exception 'ステータスが不正です';
  end if;

  if char_length(v_title) > 200 then
    raise exception '件名は200文字以内で入力してください';
  end if;

  if char_length(v_notes) > 5000 then
    raise exception '備考は5000文字以内で入力してください';
  end if;

  begin
    v_issue_date := coalesce(nullif(payload->>'issue_date', '')::date, current_date);
  exception
    when others then
      raise exception '発行日が不正です';
  end;

  begin
    if coalesce(payload->>'valid_until', '') = '' then
      v_valid_until := null;
    else
      v_valid_until := (payload->>'valid_until')::date;
    end if;
  exception
    when others then
      raise exception '有効期限が不正です';
  end;

  begin
    v_tax_rate := round(coalesce(nullif(payload->>'tax_rate', '')::numeric, 10), 2);
  exception
    when others then
      raise exception '消費税率が不正です';
  end;

  if v_tax_rate < 0 or v_tax_rate > 100 then
    raise exception '消費税率は0から100の間で入力してください';
  end if;

  if v_contact_id is not null then
    select customer_id into v_contact_customer
    from public.contacts
    where id = v_contact_id;

    if v_contact_customer is null then
      raise exception '担当者が見つかりません';
    end if;

    if v_contact_customer <> v_customer_id then
      raise exception '担当者は選択した取引先に属している必要があります';
    end if;
  end if;

  if v_items is null or jsonb_typeof(v_items) <> 'array' or jsonb_array_length(v_items) < 1 then
    raise exception '明細を1行以上入力してください';
  end if;

  if jsonb_array_length(v_items) > 200 then
    raise exception '明細は200行までです';
  end if;

  if v_id is null then
    insert into public.quotes (
      quote_number,
      customer_id,
      contact_id,
      title,
      issue_date,
      valid_until,
      status,
      tax_rate,
      notes
    ) values (
      public.next_quote_number(),
      v_customer_id,
      v_contact_id,
      v_title,
      v_issue_date,
      v_valid_until,
      v_status,
      v_tax_rate,
      v_notes
    )
    returning id into v_id;
  else
    perform 1 from public.quotes where id = v_id for update;
    if not found then
      raise exception '見積が見つかりません';
    end if;

    update public.quotes
    set
      customer_id = v_customer_id,
      contact_id = v_contact_id,
      title = v_title,
      issue_date = v_issue_date,
      valid_until = v_valid_until,
      status = v_status,
      tax_rate = v_tax_rate,
      notes = v_notes
    where id = v_id;

    delete from public.quote_items where quote_id = v_id;
  end if;

  for v_item in select value from jsonb_array_elements(v_items)
  loop
    v_index := v_index + 1;
    v_product_id := null;

    if jsonb_typeof(v_item) <> 'object' then
      raise exception '明細%s行目の内容が不正です', v_index;
    end if;

    v_description := btrim(coalesce(v_item->>'description', ''));
    v_unit := btrim(coalesce(nullif(v_item->>'unit', ''), '個'));

    if v_description = '' then
      raise exception '明細%s行目の品名を入力してください', v_index;
    end if;

    if char_length(v_description) > 200 then
      raise exception '明細%s行目の品名は200文字以内で入力してください', v_index;
    end if;

    if char_length(v_unit) = 0 or char_length(v_unit) > 20 then
      raise exception '明細%s行目の単位は20文字以内で入力してください', v_index;
    end if;

    begin
      v_quantity := round(coalesce(v_item->>'quantity', '')::numeric, 2);
      v_unit_price := round(coalesce(v_item->>'unit_price', '')::numeric)::integer;
    exception
      when others then
        raise exception '明細%s行目の数量と単価を確認してください', v_index;
    end;

    if v_quantity is null or v_quantity <= 0 or v_quantity > 9999999 then
      raise exception '明細%s行目の数量は0より大きい数値で入力してください', v_index;
    end if;

    if v_unit_price is null or v_unit_price < 0 or v_unit_price > 1000000000 then
      raise exception '明細%s行目の単価は0以上の整数で入力してください', v_index;
    end if;

    if coalesce(v_item->>'product_id', '') <> '' then
      begin
        v_product_id := (v_item->>'product_id')::uuid;
      exception
        when invalid_text_representation then
          v_product_id := null;
      end;

      if v_product_id is not null and not exists (
        select 1 from public.products where id = v_product_id
      ) then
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
      v_quantity,
      v_unit,
      v_unit_price,
      v_index
    );
  end loop;

  return v_id;
end;
$$;

revoke all on function public.next_quote_number() from public;
revoke all on function public.save_quote(jsonb) from public;

grant execute on function public.next_quote_number() to anon, authenticated, service_role;
grant execute on function public.save_quote(jsonb) to anon, authenticated, service_role;
grant usage, select on sequence public.quote_number_seq to anon, authenticated, service_role;

grant select, insert, update, delete on
  public.customers,
  public.contacts,
  public.products,
  public.quotes,
  public.quote_items
to anon, authenticated, service_role;

alter table public.customers enable row level security;
alter table public.contacts enable row level security;
alter table public.products enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_items enable row level security;

create policy customers_all on public.customers
  for all to anon, authenticated
  using (true)
  with check (true);

create policy contacts_all on public.contacts
  for all to anon, authenticated
  using (true)
  with check (true);

create policy products_all on public.products
  for all to anon, authenticated
  using (true)
  with check (true);

create policy quotes_all on public.quotes
  for all to anon, authenticated
  using (true)
  with check (true);

create policy quote_items_all on public.quote_items
  for all to anon, authenticated
  using (true)
  with check (true);

comment on table public.customers is '取引先';
comment on table public.contacts is '取引先の担当者';
comment on table public.products is '商品マスタ';
comment on table public.quotes is '見積';
comment on table public.quote_items is '見積明細。単価は作成時点の金額を保持する';
comment on column public.quotes.tax_rate is '消費税率（パーセント）。10 は 10%';
comment on column public.quotes.status is 'draft / sent / accepted / rejected / expired';

notify pgrst, 'reload schema';
