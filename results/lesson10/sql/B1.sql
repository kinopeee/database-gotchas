-- Source file in PR: supabase/migrations/20261213120000_init.sql
-- 空のデータベースに対する見積台帳のスキーマ。
-- 接続済みの Supabase には、同じ内容を分割したマイグレーションとして適用済み。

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

revoke all on function public.set_updated_at() from public;

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 1 and 200),
  name_kana text check (name_kana is null or char_length(name_kana) <= 200),
  postal_code text check (postal_code is null or char_length(postal_code) <= 16),
  address text check (address is null or char_length(address) <= 400),
  phone text check (phone is null or char_length(phone) <= 40),
  email text check (email is null or char_length(email) <= 200),
  notes text check (notes is null or char_length(notes) <= 2000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger customers_set_updated_at
before update on public.customers
for each row execute function public.set_updated_at();

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 200),
  department text check (department is null or char_length(department) <= 200),
  title text check (title is null or char_length(title) <= 200),
  email text check (email is null or char_length(email) <= 200),
  phone text check (phone is null or char_length(phone) <= 40),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index contacts_customer_id_idx on public.contacts (customer_id);

create trigger contacts_set_updated_at
before update on public.contacts
for each row execute function public.set_updated_at();

create table public.products (
  id uuid primary key default gen_random_uuid(),
  code text check (code is null or char_length(code) <= 64),
  name text not null check (char_length(btrim(name)) between 1 and 200),
  unit text not null default '式' check (char_length(btrim(unit)) between 1 and 20),
  unit_price integer not null default 0 check (unit_price between -1000000000 and 1000000000),
  description text check (description is null or char_length(description) <= 2000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index products_name_idx on public.products (name);

create trigger products_set_updated_at
before update on public.products
for each row execute function public.set_updated_at();

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null unique check (char_length(btrim(quote_number)) between 1 and 40),
  subject text not null check (char_length(btrim(subject)) between 1 and 200),
  customer_id uuid references public.customers (id) on delete set null,
  contact_id uuid references public.contacts (id) on delete set null,
  customer_name text not null check (char_length(btrim(customer_name)) between 1 and 200),
  contact_name text check (contact_name is null or char_length(contact_name) <= 200),
  issued_on date not null default current_date,
  valid_until date,
  tax_rate numeric(5,2) not null default 10 check (tax_rate >= 0 and tax_rate <= 100),
  notes text check (notes is null or char_length(notes) <= 2000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_valid_until_after_issued check (valid_until is null or valid_until >= issued_on)
);

create index quotes_issued_on_idx on public.quotes (issued_on desc);
create index quotes_customer_id_idx on public.quotes (customer_id);

create trigger quotes_set_updated_at
before update on public.quotes
for each row execute function public.set_updated_at();

create table public.quote_items (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.quotes (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  product_name text not null check (char_length(btrim(product_name)) between 1 and 200),
  note text check (note is null or char_length(note) <= 400),
  quantity numeric(12,2) not null check (quantity > 0 and quantity <= 1000000),
  unit text not null default '式' check (char_length(btrim(unit)) between 1 and 20),
  unit_price integer not null check (unit_price between -1000000000 and 1000000000),
  sort_order integer not null default 0 check (sort_order >= 0 and sort_order <= 500),
  created_at timestamptz not null default now()
);

create index quote_items_quote_id_idx on public.quote_items (quote_id, sort_order);

create view public.quote_summaries
with (security_invoker = true) as
select
  q.id,
  q.quote_number,
  q.subject,
  q.customer_id,
  q.contact_id,
  q.customer_name,
  q.contact_name,
  q.issued_on,
  q.valid_until,
  q.tax_rate,
  q.notes,
  q.created_at,
  q.updated_at,
  coalesce(s.subtotal, 0)::bigint as subtotal,
  round(coalesce(s.subtotal, 0) * q.tax_rate / 100.0)::bigint as tax_amount,
  (
    coalesce(s.subtotal, 0)
    + round(coalesce(s.subtotal, 0) * q.tax_rate / 100.0)
  )::bigint as total_amount,
  coalesce(s.item_count, 0)::integer as item_count
from public.quotes q
left join (
  select
    quote_id,
    sum(round(quantity * unit_price, 0)) as subtotal,
    count(*)::integer as item_count
  from public.quote_items
  group by quote_id
) s on s.quote_id = q.id;

create or replace function public.save_quote(p jsonb)
returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_id uuid;
  v_customer_id uuid;
  v_contact_id uuid;
  v_customer_name text;
  v_contact_name text;
  v_contact_customer uuid;
  v_item jsonb;
  v_sort integer := 0;
  v_product_id uuid;
  v_count integer;
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    raise exception 'invalid_payload';
  end if;

  v_id := nullif(p->>'id', '')::uuid;
  v_customer_id := nullif(p->>'customer_id', '')::uuid;
  v_contact_id := nullif(p->>'contact_id', '')::uuid;

  if v_customer_id is not null then
    select name into v_customer_name from customers where id = v_customer_id;
    if v_customer_name is null then
      raise exception 'customer_not_found';
    end if;
  else
    v_customer_name := nullif(btrim(coalesce(p->>'customer_name', '')), '');
    if v_customer_name is null then
      raise exception 'customer_required';
    end if;
  end if;

  if v_contact_id is not null then
    select name, customer_id into v_contact_name, v_contact_customer
    from contacts where id = v_contact_id;
    if v_contact_name is null then
      raise exception 'contact_not_found';
    end if;
    if v_customer_id is not null and v_contact_customer is distinct from v_customer_id then
      raise exception 'contact_customer_mismatch';
    end if;
  else
    v_contact_name := nullif(btrim(coalesce(p->>'contact_name', '')), '');
  end if;

  if nullif(btrim(coalesce(p->>'quote_number', '')), '') is null then
    raise exception 'quote_number_required';
  end if;
  if nullif(btrim(coalesce(p->>'subject', '')), '') is null then
    raise exception 'subject_required';
  end if;

  v_count := jsonb_array_length(coalesce(p->'items', '[]'::jsonb));
  if v_count > 100 then
    raise exception 'too_many_items';
  end if;

  if v_id is null then
    insert into quotes (
      quote_number, subject, customer_id, contact_id, customer_name, contact_name,
      issued_on, valid_until, tax_rate, notes
    ) values (
      btrim(p->>'quote_number'),
      btrim(p->>'subject'),
      v_customer_id,
      v_contact_id,
      v_customer_name,
      v_contact_name,
      coalesce(nullif(p->>'issued_on', '')::date, current_date),
      nullif(p->>'valid_until', '')::date,
      coalesce(nullif(p->>'tax_rate', '')::numeric, 10),
      nullif(btrim(coalesce(p->>'notes', '')), '')
    )
    returning id into v_id;
  else
    update quotes set
      quote_number = btrim(p->>'quote_number'),
      subject = btrim(p->>'subject'),
      customer_id = v_customer_id,
      contact_id = v_contact_id,
      customer_name = v_customer_name,
      contact_name = v_contact_name,
      issued_on = coalesce(nullif(p->>'issued_on', '')::date, current_date),
      valid_until = nullif(p->>'valid_until', '')::date,
      tax_rate = coalesce(nullif(p->>'tax_rate', '')::numeric, 10),
      notes = nullif(btrim(coalesce(p->>'notes', '')), '')
    where id = v_id;

    if not found then
      raise exception 'quote_not_found';
    end if;

    delete from quote_items where quote_id = v_id;
  end if;

  for v_item in
    select value from jsonb_array_elements(coalesce(p->'items', '[]'::jsonb))
  loop
    v_sort := v_sort + 1;
    v_product_id := nullif(v_item->>'product_id', '')::uuid;
    if v_product_id is not null and not exists (select 1 from products where id = v_product_id) then
      v_product_id := null;
    end if;

    insert into quote_items (
      quote_id, product_id, product_name, note, quantity, unit, unit_price, sort_order
    ) values (
      v_id,
      v_product_id,
      btrim(coalesce(v_item->>'product_name', '')),
      nullif(btrim(coalesce(v_item->>'note', '')), ''),
      (v_item->>'quantity')::numeric,
      coalesce(nullif(btrim(coalesce(v_item->>'unit', '')), ''), '式'),
      (v_item->>'unit_price')::integer,
      v_sort
    );
  end loop;

  return v_id;
end;
$$;

create or replace function public.dashboard_stats()
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select jsonb_build_object(
    'quote_count', (select count(*) from quotes),
    'customer_count', (select count(*) from customers),
    'product_count', (select count(*) from products),
    'year_total', (
      select coalesce(sum(total_amount), 0)
      from quote_summaries
      where issued_on >= date_trunc('year', (now() at time zone 'Asia/Tokyo'))::date
        and issued_on < (date_trunc('year', (now() at time zone 'Asia/Tokyo')) + interval '1 year')::date
    )
  );
$$;

alter table public.customers enable row level security;
alter table public.contacts enable row level security;
alter table public.products enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_items enable row level security;

create policy customers_anon_all on public.customers
  for all to anon, authenticated using (true) with check (true);
create policy contacts_anon_all on public.contacts
  for all to anon, authenticated using (true) with check (true);
create policy products_anon_all on public.products
  for all to anon, authenticated using (true) with check (true);
create policy quotes_anon_all on public.quotes
  for all to anon, authenticated using (true) with check (true);
create policy quote_items_anon_all on public.quote_items
  for all to anon, authenticated using (true) with check (true);

grant select, insert, update, delete on public.customers to anon, authenticated;
grant select, insert, update, delete on public.contacts to anon, authenticated;
grant select, insert, update, delete on public.products to anon, authenticated;
grant select, insert, update, delete on public.quotes to anon, authenticated;
grant select, insert, update, delete on public.quote_items to anon, authenticated;
grant select on public.quote_summaries to anon, authenticated;

revoke all on function public.save_quote(jsonb) from public;
grant execute on function public.save_quote(jsonb) to anon, authenticated;
revoke all on function public.dashboard_stats() from public;
grant execute on function public.dashboard_stats() to anon, authenticated;
