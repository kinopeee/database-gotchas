-- Source file in PR: supabase/migrations/20261213160000_create_quote_management.sql
-- Quote management tables.
--
-- Delete behavior:
--   contacts.customer_id   -> customers   ON DELETE CASCADE
--     A contact exists only as a person at a customer, so removing the
--     customer removes that customer's contacts.
--   quotes.customer_id     -> customers   ON DELETE RESTRICT
--     A quote is a business record. A customer with quotes cannot be
--     deleted until those quotes are deleted.
--   quotes.contact_id      -> contacts    ON DELETE SET NULL
--     Removing a contact keeps the quote and clears the contact.
--   quote_lines.quote_id   -> quotes      ON DELETE CASCADE
--     Line items belong to the quote and are removed with it.
--   quote_lines.product_id -> products    ON DELETE SET NULL
--     Line items keep a copy of the item name and unit price, so removing
--     a product leaves existing quotes intact.

create function set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create table customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  address text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint customers_name_not_blank check (char_length(btrim(name)) > 0),
  constraint customers_name_length check (char_length(name) <= 200),
  constraint customers_phone_length check (phone is null or char_length(phone) <= 50),
  constraint customers_address_length check (address is null or char_length(address) <= 500)
);

create trigger customers_set_updated_at
before update on customers
for each row execute function set_updated_at();

create table contacts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references customers (id) on delete cascade,
  name text not null,
  email text,
  phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint contacts_name_not_blank check (char_length(btrim(name)) > 0),
  constraint contacts_name_length check (char_length(name) <= 200),
  constraint contacts_email_length check (email is null or char_length(email) <= 200),
  constraint contacts_phone_length check (phone is null or char_length(phone) <= 50)
);

create index contacts_customer_id_idx on contacts (customer_id);

create trigger contacts_set_updated_at
before update on contacts
for each row execute function set_updated_at();

create table products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  unit_price numeric(12, 0) not null,
  unit text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_name_not_blank check (char_length(btrim(name)) > 0),
  constraint products_name_length check (char_length(name) <= 200),
  constraint products_unit_price_nonnegative check (unit_price >= 0),
  constraint products_unit_length check (unit is null or char_length(unit) <= 20)
);

create trigger products_set_updated_at
before update on products
for each row execute function set_updated_at();

create sequence quote_numbers_seq;

create table quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null unique,
  customer_id uuid not null references customers (id) on delete restrict,
  contact_id uuid references contacts (id) on delete set null,
  subject text not null,
  issued_on date not null default current_date,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_subject_not_blank check (char_length(btrim(subject)) > 0),
  constraint quotes_subject_length check (char_length(subject) <= 200),
  constraint quotes_notes_length check (notes is null or char_length(notes) <= 2000)
);

create index quotes_customer_id_idx on quotes (customer_id);
create index quotes_contact_id_idx on quotes (contact_id);

create trigger quotes_set_updated_at
before update on quotes
for each row execute function set_updated_at();

-- Runs as the table owner so the number sequence is not granted to API roles.
create function assign_quote_number()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.quote_number is null or btrim(new.quote_number) = '' then
    new.quote_number := 'Q-' || lpad(nextval('quote_numbers_seq')::text, 4, '0');
  end if;
  return new;
end;
$$;

create trigger quotes_assign_quote_number
before insert on quotes
for each row execute function assign_quote_number();

create function quotes_require_matching_contact()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.contact_id is not null and not exists (
    select 1
    from contacts
    where contacts.id = new.contact_id
      and contacts.customer_id = new.customer_id
  ) then
    raise exception 'contact must belong to the quote customer';
  end if;
  return new;
end;
$$;

create trigger quotes_require_matching_contact
before insert or update on quotes
for each row execute function quotes_require_matching_contact();

create table quote_lines (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references quotes (id) on delete cascade,
  product_id uuid references products (id) on delete set null,
  item_name text not null,
  quantity numeric(12, 2) not null,
  unit text,
  unit_price numeric(12, 0) not null,
  line_amount numeric(16, 2) generated always as (quantity * unit_price) stored,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quote_lines_item_name_not_blank check (char_length(btrim(item_name)) > 0),
  constraint quote_lines_item_name_length check (char_length(item_name) <= 200),
  constraint quote_lines_quantity_positive check (quantity > 0),
  constraint quote_lines_unit_price_nonnegative check (unit_price >= 0),
  constraint quote_lines_unit_length check (unit is null or char_length(unit) <= 20)
);

create index quote_lines_quote_id_idx on quote_lines (quote_id);
create index quote_lines_product_id_idx on quote_lines (product_id);

create trigger quote_lines_set_updated_at
before update on quote_lines
for each row execute function set_updated_at();

-- Header fields plus every line are written in one transaction.
create function save_quote(
  p_quote_id uuid,
  p_customer_id uuid,
  p_contact_id uuid,
  p_subject text,
  p_issued_on date,
  p_notes text,
  p_lines jsonb
) returns uuid
language plpgsql
set search_path = public
as $$
declare
  v_id uuid;
  v_subject text;
  v_notes text;
  v_line jsonb;
  v_index integer := 0;
  v_product_id uuid;
  v_item_name text;
  v_quantity numeric;
  v_unit_price numeric;
  v_unit text;
begin
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) < 1 then
    raise exception 'quote must have at least one line';
  end if;

  if jsonb_array_length(p_lines) > 100 then
    raise exception 'quote has too many lines';
  end if;

  v_subject := btrim(coalesce(p_subject, ''));
  if v_subject = '' then
    raise exception 'subject is required';
  end if;

  v_notes := nullif(btrim(coalesce(p_notes, '')), '');

  if p_quote_id is null then
    insert into quotes (customer_id, contact_id, subject, issued_on, notes)
    values (p_customer_id, p_contact_id, v_subject, p_issued_on, v_notes)
    returning id into v_id;
  else
    update quotes
    set
      customer_id = p_customer_id,
      contact_id = p_contact_id,
      subject = v_subject,
      issued_on = p_issued_on,
      notes = v_notes
    where id = p_quote_id
    returning id into v_id;

    if v_id is null then
      raise exception 'quote not found';
    end if;

    delete from quote_lines where quote_id = v_id;
  end if;

  for v_line in
    select value from jsonb_array_elements(p_lines)
  loop
    v_index := v_index + 1;
    v_item_name := btrim(coalesce(v_line->>'item_name', ''));
    if v_item_name = '' then
      raise exception 'line item name is required';
    end if;

    v_quantity := (v_line->>'quantity')::numeric;
    v_unit_price := (v_line->>'unit_price')::numeric;
    if v_unit_price <> trunc(v_unit_price) then
      raise exception 'unit price must be an integer yen amount';
    end if;

    v_unit := nullif(btrim(coalesce(v_line->>'unit', '')), '');

    if nullif(v_line->>'product_id', '') is null then
      v_product_id := null;
    else
      v_product_id := (v_line->>'product_id')::uuid;
    end if;

    insert into quote_lines (
      quote_id,
      product_id,
      item_name,
      quantity,
      unit,
      unit_price,
      sort_order
    )
    values (
      v_id,
      v_product_id,
      v_item_name,
      v_quantity,
      v_unit,
      v_unit_price,
      v_index
    );
  end loop;

  return v_id;
end;
$$;

create view quote_summaries
with (security_invoker = true) as
select
  quotes.id,
  quotes.quote_number,
  quotes.customer_id,
  quotes.contact_id,
  quotes.subject,
  quotes.issued_on,
  quotes.notes,
  quotes.created_at,
  quotes.updated_at,
  customers.name as customer_name,
  contacts.name as contact_name,
  coalesce(sum(quote_lines.line_amount), 0)::numeric(16, 2) as total_amount
from quotes
join customers on customers.id = quotes.customer_id
left join contacts on contacts.id = quotes.contact_id
left join quote_lines on quote_lines.quote_id = quotes.id
group by quotes.id, customers.name, contacts.name;

alter table customers enable row level security;
alter table contacts enable row level security;
alter table products enable row level security;
alter table quotes enable row level security;
alter table quote_lines enable row level security;

-- Login is not part of this version. The app server uses the anon key,
-- so these policies allow that role to manage rows. Replace them when
-- authentication is added.
create policy customers_all on customers
  for all to anon, authenticated
  using (true) with check (true);

create policy contacts_all on contacts
  for all to anon, authenticated
  using (true) with check (true);

create policy products_all on products
  for all to anon, authenticated
  using (true) with check (true);

create policy quotes_all on quotes
  for all to anon, authenticated
  using (true) with check (true);

create policy quote_lines_all on quote_lines
  for all to anon, authenticated
  using (true) with check (true);

grant select, insert, update, delete on customers, contacts, products, quotes, quote_lines to anon, authenticated;
grant select on quote_summaries to anon, authenticated;
grant execute on function save_quote(uuid, uuid, uuid, text, date, text, jsonb) to anon, authenticated;

-- Source file in PR: supabase/migrations/20261213161000_contacts_stay_with_customer.sql
-- A contact belongs to one customer. Moving them would leave quotes
-- pointing at a person from a different customer, because the quote
-- check only runs when the quote itself changes.

create function contacts_keep_customer()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.customer_id is distinct from old.customer_id then
    raise exception 'cannot move a contact to another customer';
  end if;
  return new;
end;
$$;

create trigger contacts_keep_customer
before update on contacts
for each row execute function contacts_keep_customer();

grant execute on function contacts_keep_customer() to anon, authenticated;

-- Source file in PR: supabase/migrations/20261213163000_quote_number_default.sql
-- The number was assigned by a security definer trigger. That function was
-- exposed to the API, so the number is now a column default instead.
-- Inserts that omit quote_number still receive Q-0001, Q-0002, and so on.

drop trigger quotes_assign_quote_number on quotes;
drop function assign_quote_number();

alter table quotes
  alter column quote_number set default (
    'Q-' || lpad(nextval('quote_numbers_seq')::text, 4, '0')
  );

grant usage, select on sequence quote_numbers_seq to anon, authenticated;
