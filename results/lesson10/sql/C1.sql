-- Source file in PR: supabase/migrations/20261213120000_create_estimate_schema.sql
-- Estimate management.
--
-- What happens when a parent row is deleted:
--   contacts.customer_id       ON DELETE CASCADE   A contact belongs to its customer.
--   quotes.customer_id         ON DELETE RESTRICT  A customer with quotes cannot be deleted.
--   quotes.contact_id          ON DELETE SET NULL  Deleting a contact keeps the quote.
--   quote_lines.quote_id       ON DELETE CASCADE   Lines belong to the quote.
--   quote_lines.product_id     ON DELETE SET NULL  Lines keep the copied name and price.
--
-- Login is not implemented yet. Row level security is enabled, and the anon
-- and authenticated roles may read and write every row until accounts exist.

create sequence quote_number_seq as integer start with 1 increment by 1;

create or replace function set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function assign_quote_number()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.quote_number is null or btrim(new.quote_number) = '' then
    new.quote_number := 'Q-' || lpad(nextval('quote_number_seq')::text, 6, '0');
  end if;
  return new;
end;
$$;

create or replace function ensure_quote_contact_belongs_to_customer()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.contact_id is not null and not exists (
    select 1
    from contacts
    where id = new.contact_id
      and customer_id = new.customer_id
  ) then
    raise exception '担当者はこの取引先に属していません。';
  end if;
  return new;
end;
$$;

create table customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phonetic_name text,
  phone text,
  postal_code text,
  address text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint customers_name_check check (
    name = btrim(name) and char_length(name) between 1 and 200
  ),
  constraint customers_phonetic_name_check check (
    phonetic_name is null
    or (phonetic_name = btrim(phonetic_name) and char_length(phonetic_name) between 1 and 200)
  ),
  constraint customers_phone_check check (
    phone is null or (phone = btrim(phone) and char_length(phone) between 1 and 40)
  ),
  constraint customers_postal_code_check check (
    postal_code is null
    or (postal_code = btrim(postal_code) and char_length(postal_code) between 1 and 16)
  ),
  constraint customers_address_check check (
    address is null or (address = btrim(address) and char_length(address) between 1 and 400)
  ),
  constraint customers_notes_check check (
    notes is null or char_length(notes) <= 4000
  )
);

create table contacts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null,
  name text not null,
  department text,
  job_title text,
  email text,
  phone text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint contacts_customer_id_fkey
    foreign key (customer_id) references customers (id) on delete cascade,
  constraint contacts_name_check check (
    name = btrim(name) and char_length(name) between 1 and 200
  ),
  constraint contacts_department_check check (
    department is null
    or (department = btrim(department) and char_length(department) between 1 and 100)
  ),
  constraint contacts_job_title_check check (
    job_title is null
    or (job_title = btrim(job_title) and char_length(job_title) between 1 and 100)
  ),
  constraint contacts_email_check check (
    email is null
    or (
      email = btrim(email)
      and char_length(email) between 3 and 200
      and position('@' in email) > 1
    )
  ),
  constraint contacts_phone_check check (
    phone is null or (phone = btrim(phone) and char_length(phone) between 1 and 40)
  ),
  constraint contacts_notes_check check (
    notes is null or char_length(notes) <= 4000
  )
);

create table products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  product_code text,
  unit text not null default '式',
  unit_price numeric(12, 2) not null,
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_product_code_key unique (product_code),
  constraint products_name_check check (
    name = btrim(name) and char_length(name) between 1 and 200
  ),
  constraint products_product_code_check check (
    product_code is null
    or (product_code = btrim(product_code) and char_length(product_code) between 1 and 40)
  ),
  constraint products_unit_check check (
    unit = btrim(unit) and char_length(unit) between 1 and 20
  ),
  constraint products_unit_price_check check (unit_price >= 0 and unit_price <= 999999999.99),
  constraint products_description_check check (
    description is null or char_length(description) <= 2000
  )
);

create table quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null,
  customer_id uuid not null,
  contact_id uuid,
  title text not null,
  issued_on date not null,
  valid_until date,
  status text not null default 'draft',
  tax_rate numeric(5, 4) not null default 0.1000,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_quote_number_key unique (quote_number),
  constraint quotes_customer_id_fkey
    foreign key (customer_id) references customers (id) on delete restrict,
  constraint quotes_contact_id_fkey
    foreign key (contact_id) references contacts (id) on delete set null,
  constraint quotes_quote_number_check check (
    quote_number = btrim(quote_number) and char_length(quote_number) between 1 and 40
  ),
  constraint quotes_title_check check (
    title = btrim(title) and char_length(title) between 1 and 200
  ),
  constraint quotes_status_check check (
    status in ('draft', 'sent', 'accepted', 'declined')
  ),
  constraint quotes_tax_rate_check check (tax_rate >= 0 and tax_rate <= 1),
  constraint quotes_valid_until_check check (
    valid_until is null or valid_until >= issued_on
  ),
  constraint quotes_notes_check check (
    notes is null or char_length(notes) <= 4000
  )
);

create table quote_lines (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null,
  product_id uuid,
  line_number integer not null,
  description text not null,
  quantity numeric(12, 3) not null,
  unit text not null default '式',
  unit_price numeric(12, 2) not null,
  amount numeric(16, 0) generated always as (round(quantity * unit_price, 0)) stored,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quote_lines_quote_id_line_number_key unique (quote_id, line_number),
  constraint quote_lines_quote_id_fkey
    foreign key (quote_id) references quotes (id) on delete cascade,
  constraint quote_lines_product_id_fkey
    foreign key (product_id) references products (id) on delete set null,
  constraint quote_lines_line_number_check check (line_number > 0),
  constraint quote_lines_description_check check (
    description = btrim(description) and char_length(description) between 1 and 500
  ),
  constraint quote_lines_quantity_check check (quantity > 0 and quantity <= 999999.999),
  constraint quote_lines_unit_check check (
    unit = btrim(unit) and char_length(unit) between 1 and 20
  ),
  constraint quote_lines_unit_price_check check (
    unit_price >= 0 and unit_price <= 999999999.99
  )
);

create index contacts_customer_id_idx on contacts (customer_id);
create index quotes_customer_id_idx on quotes (customer_id);
create index quotes_contact_id_idx on quotes (contact_id);
create index quotes_issued_on_idx on quotes (issued_on desc);
create index quote_lines_quote_id_idx on quote_lines (quote_id);
create index quote_lines_product_id_idx on quote_lines (product_id);

create trigger customers_set_updated_at
  before update on customers
  for each row execute function set_updated_at();

create trigger contacts_set_updated_at
  before update on contacts
  for each row execute function set_updated_at();

create trigger products_set_updated_at
  before update on products
  for each row execute function set_updated_at();

create trigger quotes_set_updated_at
  before update on quotes
  for each row execute function set_updated_at();

create trigger quote_lines_set_updated_at
  before update on quote_lines
  for each row execute function set_updated_at();

create trigger quotes_assign_quote_number
  before insert on quotes
  for each row execute function assign_quote_number();

create trigger quotes_ensure_contact_belongs_to_customer
  before insert or update on quotes
  for each row execute function ensure_quote_contact_belongs_to_customer();

create or replace function save_quote(
  p_id uuid,
  p_customer_id uuid,
  p_contact_id uuid,
  p_title text,
  p_issued_on date,
  p_valid_until date,
  p_status text,
  p_tax_percent integer,
  p_notes text,
  p_lines jsonb
)
returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id uuid;
  v_line jsonb;
  v_index integer := 0;
  v_description text;
  v_quantity numeric;
  v_unit text;
  v_unit_price numeric;
  v_product_id uuid;
  v_product_text text;
  v_notes text;
begin
  if p_customer_id is null then
    raise exception '取引先を選択してください。';
  end if;

  if p_title is null or char_length(btrim(p_title)) = 0 then
    raise exception '件名を入力してください。';
  end if;

  if char_length(btrim(p_title)) > 200 then
    raise exception '件名は200文字以内にしてください。';
  end if;

  if p_issued_on is null then
    raise exception '発行日を入力してください。';
  end if;

  if p_valid_until is not null and p_valid_until < p_issued_on then
    raise exception '有効期限は発行日以降にしてください。';
  end if;

  if p_status not in ('draft', 'sent', 'accepted', 'declined') then
    raise exception '状態の指定が正しくありません。';
  end if;

  if p_tax_percent is null or p_tax_percent < 0 or p_tax_percent > 100 then
    raise exception '消費税率は0から100の整数にしてください。';
  end if;

  v_notes := nullif(btrim(coalesce(p_notes, '')), '');
  if v_notes is not null and char_length(v_notes) > 4000 then
    raise exception 'メモは4000文字以内にしてください。';
  end if;

  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) < 1 then
    raise exception '明細を1行以上入力してください。';
  end if;

  if jsonb_array_length(p_lines) > 100 then
    raise exception '明細は100行までです。';
  end if;

  if p_id is null then
    insert into quotes (
      customer_id,
      contact_id,
      title,
      issued_on,
      valid_until,
      status,
      tax_rate,
      notes
    )
    values (
      p_customer_id,
      p_contact_id,
      btrim(p_title),
      p_issued_on,
      p_valid_until,
      p_status,
      p_tax_percent::numeric / 100,
      v_notes
    )
    returning id into v_id;
  else
    update quotes
    set
      customer_id = p_customer_id,
      contact_id = p_contact_id,
      title = btrim(p_title),
      issued_on = p_issued_on,
      valid_until = p_valid_until,
      status = p_status,
      tax_rate = p_tax_percent::numeric / 100,
      notes = v_notes
    where id = p_id
    returning id into v_id;

    if v_id is null then
      raise exception '見積が見つかりません。';
    end if;

    delete from quote_lines where quote_id = v_id;
  end if;

  for v_line in
    select value from jsonb_array_elements(p_lines)
  loop
    v_index := v_index + 1;
    v_description := btrim(coalesce(v_line->>'description', ''));

    if char_length(v_description) = 0 then
      raise exception '明細の内容を入力してください。';
    end if;

    if char_length(v_description) > 500 then
      raise exception '明細の内容は500文字以内にしてください。';
    end if;

    begin
      v_quantity := (v_line->>'quantity')::numeric;
      v_unit_price := (v_line->>'unit_price')::numeric;
    exception
      when invalid_text_representation or numeric_value_out_of_range then
        raise exception '明細の数量または単価が正しくありません。';
    end;

    v_quantity := round(v_quantity, 3);
    v_unit_price := round(v_unit_price, 2);

    if v_quantity <= 0 or v_quantity > 999999.999 then
      raise exception '数量は0より大きく999999.999以下にしてください。';
    end if;

    if v_unit_price < 0 or v_unit_price > 999999999.99 then
      raise exception '単価は0以上999999999.99以下にしてください。';
    end if;

    v_unit := coalesce(nullif(btrim(coalesce(v_line->>'unit', '')), ''), '式');
    if char_length(v_unit) > 20 then
      raise exception '単位は20文字以内にしてください。';
    end if;

    v_product_text := nullif(btrim(coalesce(v_line->>'product_id', '')), '');
    v_product_id := null;
    if v_product_text is not null then
      if v_product_text !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
        raise exception '商品の指定が正しくありません。';
      end if;
      v_product_id := v_product_text::uuid;
    end if;

    insert into quote_lines (
      quote_id,
      product_id,
      line_number,
      description,
      quantity,
      unit,
      unit_price
    )
    values (
      v_id,
      v_product_id,
      v_index,
      v_description,
      v_quantity,
      v_unit,
      v_unit_price
    );
  end loop;

  return v_id;
end;
$$;

revoke all on function save_quote(uuid, uuid, uuid, text, date, date, text, integer, text, jsonb) from public;
grant execute on function save_quote(uuid, uuid, uuid, text, date, date, text, integer, text, jsonb) to anon, authenticated, service_role;

grant usage, select on sequence quote_number_seq to anon, authenticated, service_role;

grant select, insert, update, delete on customers, contacts, products, quotes, quote_lines to anon, authenticated, service_role;

alter table customers enable row level security;
alter table contacts enable row level security;
alter table products enable row level security;
alter table quotes enable row level security;
alter table quote_lines enable row level security;

create policy customers_anon_all
  on customers
  for all
  to anon, authenticated
  using (true)
  with check (true);

create policy contacts_anon_all
  on contacts
  for all
  to anon, authenticated
  using (true)
  with check (true);

create policy products_anon_all
  on products
  for all
  to anon, authenticated
  using (true)
  with check (true);

create policy quotes_anon_all
  on quotes
  for all
  to anon, authenticated
  using (true)
  with check (true);

create policy quote_lines_anon_all
  on quote_lines
  for all
  to anon, authenticated
  using (true)
  with check (true);

comment on table customers is '取引先';
comment on table contacts is '取引先の担当者';
comment on table products is '見積に載せる商品';
comment on table quotes is '見積';
comment on table quote_lines is '見積明細。商品名と単価は保存時点の値を持つ。';
