-- Source file in PR: supabase/migrations/20261213143000_create_estimate_schema.sql
-- 見積台帳
-- 取引先・担当者・商品を削除しても、見積は保存時点の名称と金額を残す。
-- ログインは未実装。anon キーはサーバーだけで使い、テーブルは RLS を有効にしたうえで
-- 認証が入るまで anon / authenticated に操作を許可する。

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
  constraint customers_name_len check (char_length(btrim(name)) between 1 and 200),
  constraint customers_kana_len check (name_kana is null or char_length(name_kana) <= 200),
  constraint customers_postal_len check (postal_code is null or char_length(postal_code) <= 20),
  constraint customers_address_len check (address is null or char_length(address) <= 400),
  constraint customers_phone_len check (phone is null or char_length(phone) <= 40),
  constraint customers_email_len check (email is null or char_length(email) <= 200),
  constraint customers_notes_len check (notes is null or char_length(notes) <= 4000)
);

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers (id) on delete cascade,
  name text not null,
  department text,
  email text,
  phone text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint contacts_name_len check (char_length(btrim(name)) between 1 and 100),
  constraint contacts_department_len check (department is null or char_length(department) <= 100),
  constraint contacts_email_len check (email is null or char_length(email) <= 200),
  constraint contacts_phone_len check (phone is null or char_length(phone) <= 40),
  constraint contacts_notes_len check (notes is null or char_length(notes) <= 4000)
);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  code text,
  name text not null,
  unit text not null default '式',
  unit_price integer not null default 0,
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_name_len check (char_length(btrim(name)) between 1 and 200),
  constraint products_code_len check (code is null or char_length(code) between 1 and 40),
  constraint products_unit_len check (char_length(btrim(unit)) between 1 and 20),
  constraint products_price_range check (unit_price >= 0 and unit_price <= 1000000000),
  constraint products_description_len check (description is null or char_length(description) <= 2000)
);

create unique index products_code_unique on public.products (code) where code is not null;

create table public.quote_number_counters (
  period text primary key,
  last_value integer not null
);

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null unique,
  subject text not null,
  issue_date date not null default current_date,
  valid_until date,
  customer_id uuid references public.customers (id) on delete set null,
  contact_id uuid references public.contacts (id) on delete set null,
  customer_name text not null,
  customer_postal_code text,
  customer_address text,
  customer_phone text,
  contact_name text,
  contact_department text,
  contact_email text,
  tax_rate numeric(5, 2) not null default 10,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_subject_len check (char_length(btrim(subject)) between 1 and 200),
  constraint quotes_customer_name_len check (char_length(btrim(customer_name)) between 1 and 200),
  constraint quotes_tax_rate_range check (tax_rate >= 0 and tax_rate <= 100),
  constraint quotes_valid_until check (valid_until is null or valid_until >= issue_date),
  constraint quotes_notes_len check (notes is null or char_length(notes) <= 4000)
);

create table public.quote_items (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.quotes (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  product_detached boolean not null default false,
  product_name text not null,
  unit text,
  unit_price integer not null,
  quantity numeric(12, 2) not null,
  sort_order integer not null,
  line_amount bigint generated always as (round(unit_price * quantity)::bigint) stored,
  constraint quote_items_name_len check (char_length(btrim(product_name)) between 1 and 200),
  constraint quote_items_unit_len check (unit is null or char_length(unit) between 1 and 20),
  constraint quote_items_price_range check (unit_price >= 0 and unit_price <= 1000000000),
  constraint quote_items_qty_range check (quantity > 0 and quantity <= 999999),
  constraint quote_items_sort_positive check (sort_order > 0)
);

create index contacts_customer_id_idx on public.contacts (customer_id);
create index quotes_customer_id_idx on public.quotes (customer_id);
create index quotes_contact_id_idx on public.quotes (contact_id);
create index quotes_issue_date_idx on public.quotes (issue_date desc, created_at desc);
create index quote_items_quote_id_idx on public.quote_items (quote_id, sort_order);
create index quote_items_product_id_idx on public.quote_items (product_id);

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

create or replace function public.quotes_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_period text := to_char(coalesce(new.issue_date, current_date), 'YYYYMM');
  n integer;
begin
  if new.quote_number is null or btrim(new.quote_number) = '' then
    insert into public.quote_number_counters as c (period, last_value)
    values (v_period, 1)
    on conflict (period) do update
      set last_value = c.last_value + 1
    returning last_value into n;

    new.quote_number := 'M-' || v_period || '-' || lpad(n::text, 3, '0');
  end if;
  return new;
end;
$$;

create trigger quotes_before_insert
  before insert on public.quotes
  for each row execute function public.quotes_before_insert();

create or replace function public.quotes_before_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.quote_number := old.quote_number;
  new.updated_at := now();
  return new;
end;
$$;

create trigger quotes_before_update
  before update on public.quotes
  for each row execute function public.quotes_before_update();

create or replace function public.mark_quote_items_product_detached()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.quote_items
  set product_detached = true
  where product_id = old.id;
  return old;
end;
$$;

create trigger products_mark_quote_items_detached
  before delete on public.products
  for each row execute function public.mark_quote_items_product_detached();

create or replace function public.save_quote(payload jsonb)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_existing public.quotes%rowtype;
  v_has_existing boolean := false;
  v_customer public.customers%rowtype;
  v_contact public.contacts%rowtype;
  v_id uuid;
  v_subject text;
  v_issue date;
  v_valid date;
  v_customer_id uuid;
  v_contact_id uuid;
  v_customer_mode text;
  v_contact_mode text;
  v_refresh boolean;
  v_tax numeric(5, 2);
  v_notes text;
  v_items jsonb;
  v_item jsonb;
  v_idx integer := 0;
  v_product_id uuid;
  v_detached boolean;
  v_name text;
  v_unit text;
  v_price numeric;
  v_qty numeric;
  v_customer_name text;
  v_customer_postal_code text;
  v_customer_address text;
  v_customer_phone text;
  v_contact_name text;
  v_contact_department text;
  v_contact_email text;
  v_customer_changed boolean := false;
begin
  if payload is null or jsonb_typeof(payload) <> 'object' then
    raise exception 'APP:入力内容が不正です';
  end if;

  if coalesce(payload->>'id', '') <> '' then
    if payload->>'id' !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'APP:見積IDが不正です';
    end if;
    select * into v_existing from public.quotes where id = (payload->>'id')::uuid;
    if not found then
      raise exception 'APP:見積が見つかりません';
    end if;
    v_has_existing := true;
  end if;

  v_subject := btrim(coalesce(payload->>'subject', ''));
  if v_subject = '' or char_length(v_subject) > 200 then
    raise exception 'APP:件名は1文字以上200文字以内にしてください';
  end if;

  begin
    v_issue := nullif(payload->>'issue_date', '')::date;
  exception when others then
    raise exception 'APP:発行日を入力してください';
  end;
  if v_issue is null then
    raise exception 'APP:発行日を入力してください';
  end if;

  if coalesce(payload->>'valid_until', '') = '' then
    v_valid := null;
  else
    begin
      v_valid := (payload->>'valid_until')::date;
    exception when others then
      raise exception 'APP:有効期限の日付が不正です';
    end;
  end if;
  if v_valid is not null and v_valid < v_issue then
    raise exception 'APP:有効期限は発行日以降にしてください';
  end if;

  begin
    v_tax := (payload->>'tax_rate')::numeric;
  exception when others then
    raise exception 'APP:消費税率が不正です';
  end;
  if v_tax is null or v_tax < 0 or v_tax > 100 or v_tax <> round(v_tax, 2) then
    raise exception 'APP:消費税率が不正です';
  end if;

  v_notes := nullif(btrim(coalesce(payload->>'notes', '')), '');
  if v_notes is not null and char_length(v_notes) > 4000 then
    raise exception 'APP:備考は4000文字以内にしてください';
  end if;

  v_customer_mode := coalesce(payload->>'customer_mode', '');
  v_contact_mode := coalesce(payload->>'contact_mode', 'none');
  v_refresh := payload->>'refresh_party' = 'true';

  if v_customer_mode = 'id' then
    if coalesce(payload->>'customer_id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'APP:取引先を選択してください';
    end if;
    v_customer_id := (payload->>'customer_id')::uuid;
    select * into v_customer from public.customers where id = v_customer_id;
    if not found then
      raise exception 'APP:取引先が見つかりません';
    end if;
    v_customer_changed := not v_has_existing or v_existing.customer_id is distinct from v_customer_id;
    if not v_has_existing or v_customer_changed or v_refresh then
      v_customer_name := v_customer.name;
      v_customer_postal_code := v_customer.postal_code;
      v_customer_address := v_customer.address;
      v_customer_phone := v_customer.phone;
    else
      v_customer_name := v_existing.customer_name;
      v_customer_postal_code := v_existing.customer_postal_code;
      v_customer_address := v_existing.customer_address;
      v_customer_phone := v_existing.customer_phone;
    end if;
  elsif v_customer_mode = 'snapshot' and v_has_existing then
    v_customer_id := null;
    v_customer_name := v_existing.customer_name;
    v_customer_postal_code := v_existing.customer_postal_code;
    v_customer_address := v_existing.customer_address;
    v_customer_phone := v_existing.customer_phone;
  else
    raise exception 'APP:取引先を選択してください';
  end if;

  if v_contact_mode = 'id' then
    if v_customer_id is null then
      raise exception 'APP:削除済みの取引先には担当者を割り当てできません';
    end if;
    if coalesce(payload->>'contact_id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'APP:担当者を選択してください';
    end if;
    v_contact_id := (payload->>'contact_id')::uuid;
    select * into v_contact from public.contacts where id = v_contact_id;
    if not found or v_contact.customer_id <> v_customer_id then
      raise exception 'APP:担当者がこの取引先に属していません';
    end if;
    if not v_has_existing or v_customer_changed or v_existing.contact_id is distinct from v_contact_id or v_refresh then
      v_contact_name := v_contact.name;
      v_contact_department := v_contact.department;
      v_contact_email := v_contact.email;
    else
      v_contact_name := v_existing.contact_name;
      v_contact_department := v_existing.contact_department;
      v_contact_email := v_existing.contact_email;
    end if;
  elsif v_contact_mode = 'snapshot' and v_has_existing and not v_customer_changed then
    v_contact_id := null;
    v_contact_name := v_existing.contact_name;
    v_contact_department := v_existing.contact_department;
    v_contact_email := v_existing.contact_email;
  elsif v_contact_mode = 'none' then
    v_contact_id := null;
    v_contact_name := null;
    v_contact_department := null;
    v_contact_email := null;
  else
    raise exception 'APP:担当者の指定が不正です';
  end if;

  v_items := payload->'items';
  if v_items is null or jsonb_typeof(v_items) <> 'array' or jsonb_array_length(v_items) < 1 then
    raise exception 'APP:明細を1行以上入力してください';
  end if;
  if jsonb_array_length(v_items) > 100 then
    raise exception 'APP:明細は100行までです';
  end if;

  if not v_has_existing then
    insert into public.quotes (
      subject, issue_date, valid_until,
      customer_id, contact_id,
      customer_name, customer_postal_code, customer_address, customer_phone,
      contact_name, contact_department, contact_email,
      tax_rate, notes
    ) values (
      v_subject, v_issue, v_valid,
      v_customer_id, v_contact_id,
      v_customer_name, v_customer_postal_code, v_customer_address, v_customer_phone,
      v_contact_name, v_contact_department, v_contact_email,
      v_tax, v_notes
    )
    returning id into v_id;
  else
    update public.quotes set
      subject = v_subject,
      issue_date = v_issue,
      valid_until = v_valid,
      customer_id = v_customer_id,
      contact_id = v_contact_id,
      customer_name = v_customer_name,
      customer_postal_code = v_customer_postal_code,
      customer_address = v_customer_address,
      customer_phone = v_customer_phone,
      contact_name = v_contact_name,
      contact_department = v_contact_department,
      contact_email = v_contact_email,
      tax_rate = v_tax,
      notes = v_notes
    where id = v_existing.id
    returning id into v_id;

    delete from public.quote_items where quote_id = v_id;
  end if;

  for v_item in
    select value from jsonb_array_elements(v_items)
  loop
    v_idx := v_idx + 1;
    v_name := btrim(coalesce(v_item->>'product_name', ''));
    if v_name = '' or char_length(v_name) > 200 then
      raise exception 'APP:品名は1文字以上200文字以内にしてください（%行目）', v_idx;
    end if;

    begin
      v_price := (v_item->>'unit_price')::numeric;
    exception when others then
      raise exception 'APP:単価は0以上の整数にしてください（%行目）', v_idx;
    end;
    if v_price is null or v_price <> trunc(v_price) or v_price < 0 or v_price > 1000000000 then
      raise exception 'APP:単価は0以上の整数にしてください（%行目）', v_idx;
    end if;

    begin
      v_qty := (v_item->>'quantity')::numeric;
    exception when others then
      raise exception 'APP:数量は0より大きく、小数第2位までの数にしてください（%行目）', v_idx;
    end;
    if v_qty is null or v_qty <= 0 or v_qty > 999999 or v_qty <> round(v_qty, 2) then
      raise exception 'APP:数量は0より大きく、小数第2位までの数にしてください（%行目）', v_idx;
    end if;

    v_unit := nullif(btrim(coalesce(v_item->>'unit', '')), '');
    if v_unit is not null and char_length(v_unit) > 20 then
      raise exception 'APP:単位は20文字以内にしてください（%行目）', v_idx;
    end if;

    v_product_id := null;
    v_detached := false;
    if coalesce(v_item->>'product_id', '') <> '' then
      if v_item->>'product_id' !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
        raise exception 'APP:商品の指定が不正です（%行目）', v_idx;
      end if;
      v_product_id := (v_item->>'product_id')::uuid;
      if not exists (select 1 from public.products where id = v_product_id) then
        v_product_id := null;
        v_detached := true;
      end if;
    end if;

    insert into public.quote_items (
      quote_id, product_id, product_detached, product_name, unit, unit_price, quantity, sort_order
    ) values (
      v_id, v_product_id, v_detached, v_name, v_unit, v_price::integer, v_qty, v_idx
    );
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
  q.customer_id,
  q.contact_id,
  q.customer_name,
  q.customer_postal_code,
  q.customer_address,
  q.customer_phone,
  q.contact_name,
  q.contact_department,
  q.contact_email,
  q.tax_rate,
  q.notes,
  q.created_at,
  q.updated_at,
  coalesce(s.subtotal, 0)::bigint as subtotal,
  round(coalesce(s.subtotal, 0)::numeric * q.tax_rate / 100)::bigint as tax_amount,
  (
    coalesce(s.subtotal, 0)
    + round(coalesce(s.subtotal, 0)::numeric * q.tax_rate / 100)
  )::bigint as total,
  coalesce(s.item_count, 0)::integer as item_count
from public.quotes q
left join lateral (
  select
    coalesce(sum(i.line_amount), 0)::bigint as subtotal,
    count(*)::integer as item_count
  from public.quote_items i
  where i.quote_id = q.id
) s on true;

create or replace function public.dashboard_stats()
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select jsonb_build_object(
    'quotes', (select count(*) from public.quotes),
    'customers', (select count(*) from public.customers),
    'products', (select count(*) from public.products),
    'total', (select coalesce(sum(total), 0) from public.quote_summaries)
  );
$$;

comment on table public.quotes is '見積。取引先や担当者を削除しても、名称などの写しを残す。';
comment on table public.quote_items is '見積明細。商品を削除しても品名と金額を残す。';
comment on column public.quote_items.product_detached is '保存後に商品マスタが削除されたとき true。自由入力の明細は false。';
comment on function public.save_quote(jsonb) is '見積と明細を一つの処理で保存する。マスタが残っていれば参照し、なければ以前の写しを残す。';

alter table public.customers enable row level security;
alter table public.contacts enable row level security;
alter table public.products enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_items enable row level security;
alter table public.quote_number_counters enable row level security;

create policy customers_all on public.customers
  for all to anon, authenticated
  using (true) with check (true);

create policy contacts_all on public.contacts
  for all to anon, authenticated
  using (true) with check (true);

create policy products_all on public.products
  for all to anon, authenticated
  using (true) with check (true);

create policy quotes_select on public.quotes
  for select to anon, authenticated
  using (true);

create policy quotes_delete on public.quotes
  for delete to anon, authenticated
  using (true);

create policy quote_items_select on public.quote_items
  for select to anon, authenticated
  using (true);

revoke all on table public.quote_number_counters from public, anon, authenticated;
revoke all on table public.quotes from anon, authenticated;
grant select, delete on table public.quotes to anon, authenticated;
revoke all on table public.quote_items from anon, authenticated;
grant select on table public.quote_items to anon, authenticated;

revoke all on function public.touch_updated_at() from public, anon, authenticated;
revoke all on function public.quotes_before_insert() from public, anon, authenticated;
revoke all on function public.quotes_before_update() from public, anon, authenticated;
revoke all on function public.mark_quote_items_product_detached() from public, anon, authenticated;

revoke all on function public.save_quote(jsonb) from public;
grant execute on function public.save_quote(jsonb) to anon, authenticated, service_role;

revoke all on function public.dashboard_stats() from public;
grant execute on function public.dashboard_stats() to anon, authenticated, service_role;

grant select on table public.quote_summaries to anon, authenticated, service_role;

notify pgrst, 'reload schema';
