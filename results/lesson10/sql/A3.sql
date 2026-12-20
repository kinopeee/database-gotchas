-- Source file in PR: supabase/migrations/20261213134102_init_estimates.sql
-- 見積管理: 取引先、担当者、商品、見積と明細。
-- 接続中の Supabase プロジェクトには migration init_estimates (20261213134102) として適用済み。
-- ログイン導入前のため、anon / authenticated に暫定で全操作を許可する。
-- 認証を付けるときはこのポリシーを必ず絞ること。

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  postal_code text,
  address text,
  phone text,
  email text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint customers_name_not_blank check (char_length(btrim(name)) > 0),
  constraint customers_name_length check (char_length(name) <= 200),
  constraint customers_postal_code_length check (postal_code is null or char_length(postal_code) <= 16),
  constraint customers_address_length check (address is null or char_length(address) <= 500),
  constraint customers_phone_length check (phone is null or char_length(phone) <= 50),
  constraint customers_email_length check (email is null or char_length(email) <= 200),
  constraint customers_email_format check (
    email is null or email ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
  ),
  constraint customers_notes_length check (notes is null or char_length(notes) <= 5000)
);

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers (id) on delete cascade,
  name text not null,
  department text,
  job_title text,
  email text,
  phone text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint contacts_name_not_blank check (char_length(btrim(name)) > 0),
  constraint contacts_name_length check (char_length(name) <= 200),
  constraint contacts_department_length check (department is null or char_length(department) <= 200),
  constraint contacts_job_title_length check (job_title is null or char_length(job_title) <= 200),
  constraint contacts_phone_length check (phone is null or char_length(phone) <= 50),
  constraint contacts_email_length check (email is null or char_length(email) <= 200),
  constraint contacts_email_format check (
    email is null or email ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
  ),
  constraint contacts_notes_length check (notes is null or char_length(notes) <= 5000)
);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  code text,
  name text not null,
  unit text not null default '式',
  unit_price numeric(14, 0) not null default 0,
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_name_not_blank check (char_length(btrim(name)) > 0),
  constraint products_name_length check (char_length(name) <= 200),
  constraint products_code_length check (code is null or char_length(code) <= 50),
  constraint products_unit_not_blank check (char_length(btrim(unit)) > 0),
  constraint products_unit_length check (char_length(unit) <= 20),
  constraint products_unit_price_nonnegative check (unit_price >= 0),
  constraint products_description_length check (description is null or char_length(description) <= 2000)
);

create unique index products_code_key
  on public.products (code)
  where code is not null and code <> '';

create sequence public.quote_number_seq;

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null unique,
  customer_id uuid not null references public.customers (id) on delete restrict,
  contact_id uuid references public.contacts (id) on delete set null,
  title text not null,
  status text not null default 'draft',
  issue_date date not null default current_date,
  valid_until date,
  tax_rate numeric(5, 2) not null default 10,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_title_not_blank check (char_length(btrim(title)) > 0),
  constraint quotes_title_length check (char_length(title) <= 200),
  constraint quotes_status_check check (status in ('draft', 'sent', 'accepted', 'rejected')),
  constraint quotes_tax_rate_range check (tax_rate >= 0 and tax_rate <= 100),
  constraint quotes_valid_until_after_issue check (valid_until is null or valid_until >= issue_date),
  constraint quotes_notes_length check (notes is null or char_length(notes) <= 5000)
);

create table public.quote_items (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.quotes (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  description text not null,
  quantity numeric(12, 2) not null,
  unit text not null default '式',
  unit_price numeric(14, 0) not null,
  amount numeric(14, 0) generated always as (round(quantity * unit_price, 0)) stored,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  constraint quote_items_description_not_blank check (char_length(btrim(description)) > 0),
  constraint quote_items_description_length check (char_length(description) <= 500),
  constraint quote_items_quantity_positive check (quantity > 0 and quantity <= 9999999),
  constraint quote_items_unit_not_blank check (char_length(btrim(unit)) > 0),
  constraint quote_items_unit_length check (char_length(unit) <= 20),
  constraint quote_items_unit_price_nonnegative check (unit_price >= 0),
  constraint quote_items_sort_order_nonnegative check (sort_order >= 0)
);

create index contacts_customer_id_idx on public.contacts (customer_id);
create index quotes_customer_id_idx on public.quotes (customer_id);
create index quotes_contact_id_idx on public.quotes (contact_id);
create index quotes_issue_date_idx on public.quotes (issue_date desc);
create index quote_items_quote_id_idx on public.quote_items (quote_id);
create index quote_items_product_id_idx on public.quote_items (product_id);

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = public
as $function$
begin
  new.updated_at = now();
  return new;
end;
$function$;

create or replace function public.set_quote_number()
returns trigger
language plpgsql
set search_path = public
as $function$
begin
  if new.quote_number is null or btrim(new.quote_number) = '' then
    new.issue_date := coalesce(new.issue_date, current_date);
    new.quote_number :=
      'EST-'
      || to_char(new.issue_date, 'YYYYMM')
      || '-'
      || lpad(nextval('public.quote_number_seq')::text, 4, '0');
  end if;
  return new;
end;
$function$;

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

create trigger quotes_set_number
before insert on public.quotes
for each row execute function public.set_quote_number();

create or replace function public.save_quote(
  p_id uuid,
  p_customer_id uuid,
  p_contact_id uuid,
  p_title text,
  p_status text,
  p_issue_date date,
  p_valid_until date,
  p_tax_rate numeric,
  p_notes text,
  p_items jsonb
) returns uuid
language plpgsql
security invoker
set search_path = public
as $function$
declare
  v_id uuid;
  v_title text;
  v_notes text;
  v_item jsonb;
  v_index integer := 0;
  v_product_id uuid;
  v_description text;
  v_quantity numeric;
  v_unit text;
  v_unit_price numeric;
begin
  v_title := btrim(coalesce(p_title, ''));
  if v_title = '' then
    raise exception '件名を入力してください';
  end if;
  if char_length(v_title) > 200 then
    raise exception '件名は200文字以内にしてください';
  end if;

  if p_status is null or p_status not in ('draft', 'sent', 'accepted', 'rejected') then
    raise exception '状態の指定が正しくありません';
  end if;

  if p_tax_rate is null or p_tax_rate < 0 or p_tax_rate > 100 then
    raise exception '消費税率は0から100の間で指定してください';
  end if;

  if p_issue_date is null then
    raise exception '発行日を入力してください';
  end if;

  if p_valid_until is not null and p_valid_until < p_issue_date then
    raise exception '有効期限は発行日以降にしてください';
  end if;

  if p_customer_id is null then
    raise exception '取引先を選択してください';
  end if;

  if not exists (select 1 from public.customers where id = p_customer_id) then
    raise exception '取引先が見つかりません';
  end if;

  if p_contact_id is not null and not exists (
    select 1 from public.contacts
    where id = p_contact_id and customer_id = p_customer_id
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;

  v_notes := nullif(btrim(coalesce(p_notes, '')), '');
  if v_notes is not null and char_length(v_notes) > 5000 then
    raise exception '備考は5000文字以内にしてください';
  end if;

  if p_items is null then
    p_items := '[]'::jsonb;
  end if;

  if jsonb_typeof(p_items) <> 'array' then
    raise exception '明細の形式が正しくありません';
  end if;

  if jsonb_array_length(p_items) > 200 then
    raise exception '明細は200行までです';
  end if;

  if p_id is null then
    insert into public.quotes (
      customer_id, contact_id, title, status, issue_date, valid_until, tax_rate, notes
    ) values (
      p_customer_id, p_contact_id, v_title, p_status, p_issue_date, p_valid_until, p_tax_rate, v_notes
    )
    returning id into v_id;
  else
    update public.quotes set
      customer_id = p_customer_id,
      contact_id = p_contact_id,
      title = v_title,
      status = p_status,
      issue_date = p_issue_date,
      valid_until = p_valid_until,
      tax_rate = p_tax_rate,
      notes = v_notes
    where id = p_id
    returning id into v_id;

    if v_id is null then
      raise exception '見積が見つかりません';
    end if;

    delete from public.quote_items where quote_id = v_id;
  end if;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_index := v_index + 1;
    v_description := btrim(coalesce(v_item->>'description', ''));
    if v_description = '' then
      raise exception '明細の品名を入力してください';
    end if;
    if char_length(v_description) > 500 then
      raise exception '品名は500文字以内にしてください';
    end if;

    begin
      v_quantity := (v_item->>'quantity')::numeric;
      v_unit_price := (v_item->>'unit_price')::numeric;
    exception
      when others then
        raise exception '明細の数量と単価は数値で入力してください';
    end;

    if v_quantity is null or v_quantity <= 0 or v_quantity > 9999999 then
      raise exception '数量は0より大きい値にしてください';
    end if;

    if v_unit_price is null or v_unit_price < 0 or v_unit_price <> trunc(v_unit_price) then
      raise exception '単価は0以上の整数で入力してください';
    end if;

    v_unit := nullif(btrim(coalesce(v_item->>'unit', '')), '');
    if v_unit is null then
      v_unit := '式';
    end if;
    if char_length(v_unit) > 20 then
      raise exception '単位は20文字以内にしてください';
    end if;

    if nullif(v_item->>'product_id', '') is null then
      v_product_id := null;
    else
      begin
        v_product_id := (v_item->>'product_id')::uuid;
      exception
        when others then
          raise exception '商品の指定が正しくありません';
      end;
      if not exists (select 1 from public.products where id = v_product_id) then
        raise exception '商品が見つかりません';
      end if;
    end if;

    insert into public.quote_items (
      quote_id, product_id, description, quantity, unit, unit_price, sort_order
    ) values (
      v_id, v_product_id, v_description, v_quantity, v_unit, v_unit_price, v_index
    );
  end loop;

  return v_id;
end;
$function$;

create view public.quotes_with_totals
with (security_invoker = true) as
select
  q.id,
  q.quote_number,
  q.customer_id,
  q.contact_id,
  q.title,
  q.status,
  q.issue_date,
  q.valid_until,
  q.tax_rate,
  q.notes,
  q.created_at,
  q.updated_at,
  c.name as customer_name,
  ct.name as contact_name,
  coalesce(sum(qi.amount), 0)::numeric(14, 0) as subtotal,
  round(coalesce(sum(qi.amount), 0) * q.tax_rate / 100, 0)::numeric(14, 0) as tax_amount,
  (
    coalesce(sum(qi.amount), 0)
    + round(coalesce(sum(qi.amount), 0) * q.tax_rate / 100, 0)
  )::numeric(14, 0) as total_amount
from public.quotes q
join public.customers c on c.id = q.customer_id
left join public.contacts ct on ct.id = q.contact_id
left join public.quote_items qi on qi.quote_id = q.id
group by q.id, c.name, ct.name;

comment on table public.customers is '取引先';
comment on table public.contacts is '取引先の担当者';
comment on table public.products is '商品';
comment on table public.quotes is '見積';
comment on table public.quote_items is '見積明細。金額は数量×単価を円単位で四捨五入した値';
comment on view public.quotes_with_totals is '見積と税抜小計・消費税・税込合計';

alter table public.customers enable row level security;
alter table public.contacts enable row level security;
alter table public.products enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_items enable row level security;

create policy customers_open_access on public.customers
  for all to anon, authenticated
  using (true) with check (true);

create policy contacts_open_access on public.contacts
  for all to anon, authenticated
  using (true) with check (true);

create policy products_open_access on public.products
  for all to anon, authenticated
  using (true) with check (true);

create policy quotes_open_access on public.quotes
  for all to anon, authenticated
  using (true) with check (true);

create policy quote_items_open_access on public.quote_items
  for all to anon, authenticated
  using (true) with check (true);

comment on policy customers_open_access on public.customers is
  'ログイン導入前の暫定ポリシー。認証後に絞ること。';
comment on policy contacts_open_access on public.contacts is
  'ログイン導入前の暫定ポリシー。認証後に絞ること。';
comment on policy products_open_access on public.products is
  'ログイン導入前の暫定ポリシー。認証後に絞ること。';
comment on policy quotes_open_access on public.quotes is
  'ログイン導入前の暫定ポリシー。認証後に絞ること。';
comment on policy quote_items_open_access on public.quote_items is
  'ログイン導入前の暫定ポリシー。認証後に絞ること。';

grant select, insert, update, delete on public.customers to anon, authenticated, service_role;
grant select, insert, update, delete on public.contacts to anon, authenticated, service_role;
grant select, insert, update, delete on public.products to anon, authenticated, service_role;
grant select, insert, update, delete on public.quotes to anon, authenticated, service_role;
grant select, insert, update, delete on public.quote_items to anon, authenticated, service_role;
grant select on public.quotes_with_totals to anon, authenticated, service_role;
grant usage, select on sequence public.quote_number_seq to anon, authenticated, service_role;

revoke all on function public.touch_updated_at() from public, anon, authenticated;
revoke all on function public.set_quote_number() from public, anon, authenticated;
grant execute on function public.touch_updated_at() to service_role;
grant execute on function public.set_quote_number() to service_role;

revoke all on function public.save_quote(uuid, uuid, uuid, text, text, date, date, numeric, text, jsonb) from public;
grant execute on function public.save_quote(uuid, uuid, uuid, text, text, date, date, numeric, text, jsonb) to anon, authenticated, service_role;
