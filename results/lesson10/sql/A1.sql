-- Source file in PR: supabase/schema.sql
-- 見積・取引先・担当者・商品
-- ログイン実装前のため、anon / authenticated に読み書きを許可する。
-- 認証を足したらこのポリシーを外して締める。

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
  name_kana text,
  postal_code text,
  address text,
  phone text,
  email text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint customers_name_not_blank check (length(btrim(name)) > 0)
);

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers (id) on delete cascade,
  name text not null,
  department text,
  title text,
  phone text,
  email text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint contacts_name_not_blank check (length(btrim(name)) > 0)
);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  sku text,
  name text not null,
  unit text not null default '式',
  unit_price numeric(14, 0) not null default 0,
  tax_rate numeric(5, 2) not null default 10,
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_name_not_blank check (length(btrim(name)) > 0),
  constraint products_unit_not_blank check (length(btrim(unit)) > 0),
  constraint products_unit_price_nonnegative check (unit_price >= 0),
  constraint products_tax_rate_range check (tax_rate >= 0 and tax_rate <= 100),
  constraint products_sku_unique unique (sku),
  constraint products_sku_not_blank check (sku is null or length(btrim(sku)) > 0)
);

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null,
  customer_id uuid not null references public.customers (id) on delete restrict,
  contact_id uuid references public.contacts (id) on delete set null,
  subject text not null,
  issued_on date not null default current_date,
  valid_until date,
  status text not null default 'draft',
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_number_unique unique (quote_number),
  constraint quotes_number_not_blank check (length(btrim(quote_number)) > 0),
  constraint quotes_subject_not_blank check (length(btrim(subject)) > 0),
  constraint quotes_status_known check (status in ('draft', 'sent', 'accepted', 'rejected')),
  constraint quotes_valid_until_after_issue check (valid_until is null or valid_until >= issued_on)
);

create table public.quote_lines (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.quotes (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  line_no integer not null,
  name text not null,
  quantity numeric(12, 2) not null,
  unit text not null default '式',
  unit_price numeric(14, 0) not null,
  tax_rate numeric(5, 2) not null default 10,
  note text,
  constraint quote_lines_unique_no unique (quote_id, line_no),
  constraint quote_lines_name_not_blank check (length(btrim(name)) > 0),
  constraint quote_lines_quantity_positive check (quantity > 0),
  constraint quote_lines_unit_not_blank check (length(btrim(unit)) > 0),
  constraint quote_lines_unit_price_nonnegative check (unit_price >= 0),
  constraint quote_lines_tax_rate_range check (tax_rate >= 0 and tax_rate <= 100)
);

create index contacts_customer_id_idx on public.contacts (customer_id);
create index quotes_customer_id_idx on public.quotes (customer_id);
create index quotes_contact_id_idx on public.quotes (contact_id);
create index quotes_issued_on_idx on public.quotes (issued_on desc);
create index quotes_status_idx on public.quotes (status);
create index quote_lines_quote_id_idx on public.quote_lines (quote_id);
create index quote_lines_product_id_idx on public.quote_lines (product_id);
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

create sequence public.quote_number_seq;

create or replace function public.next_quote_number()
returns text
language plpgsql
set search_path = public
as $$
declare
  n bigint;
begin
  n := nextval('public.quote_number_seq');
  return 'Q-' || to_char(current_date, 'YYYY') || '-' || lpad(n::text, 4, '0');
end;
$$;

-- 明細金額は四捨五入。消費税は税率ごとの税抜合計に対して切り捨て。
create or replace view public.quote_summaries
with (security_invoker = true) as
select
  q.id,
  q.quote_number,
  q.customer_id,
  q.contact_id,
  q.subject,
  q.issued_on,
  q.valid_until,
  q.status,
  q.notes,
  q.created_at,
  q.updated_at,
  c.name as customer_name,
  ct.name as contact_name,
  coalesce(t.subtotal, 0)::bigint as subtotal,
  coalesce(t.tax_amount, 0)::bigint as tax_amount,
  coalesce(t.total, 0)::bigint as total
from public.quotes q
join public.customers c on c.id = q.customer_id
left join public.contacts ct on ct.id = q.contact_id
left join (
  select
    quote_id,
    sum(line_amount) as subtotal,
    sum(tax_amount) as tax_amount,
    sum(line_amount + tax_amount) as total
  from (
    select
      quote_id,
      tax_rate,
      sum(round(quantity * unit_price, 0)) as line_amount,
      floor(sum(round(quantity * unit_price, 0)) * tax_rate / 100) as tax_amount
    from public.quote_lines
    group by quote_id, tax_rate
  ) grouped
  group by quote_id
) t on t.quote_id = q.id;

create or replace function public.save_quote(
  p_id uuid,
  p_quote_number text,
  p_customer_id uuid,
  p_contact_id uuid,
  p_subject text,
  p_issued_on date,
  p_valid_until date,
  p_status text,
  p_notes text,
  p_lines jsonb
)
returns uuid
language plpgsql
set search_path = public
as $$
declare
  v_quote_id uuid;
  v_number text;
  v_line jsonb;
  v_line_no integer := 0;
  v_name text;
  v_quantity numeric;
  v_unit text;
  v_price numeric;
  v_tax numeric;
  v_product uuid;
  v_note text;
  v_product_raw text;
begin
  if p_customer_id is null then
    raise exception '取引先を選択してください';
  end if;

  if p_subject is null or length(btrim(p_subject)) = 0 then
    raise exception '件名を入力してください';
  end if;

  if length(btrim(p_subject)) > 200 then
    raise exception '件名は200文字以内にしてください';
  end if;

  if p_issued_on is null then
    raise exception '発行日を入力してください';
  end if;

  if p_valid_until is not null and p_valid_until < p_issued_on then
    raise exception '有効期限は発行日以降にしてください';
  end if;

  if p_status is null or p_status not in ('draft', 'sent', 'accepted', 'rejected') then
    raise exception 'ステータスが正しくありません';
  end if;

  if p_notes is not null and length(btrim(p_notes)) > 4000 then
    raise exception '備考は4000文字以内にしてください';
  end if;

  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    raise exception '明細を1行以上入力してください';
  end if;

  if jsonb_array_length(p_lines) > 200 then
    raise exception '明細は200行までです';
  end if;

  if p_quote_number is null or length(btrim(p_quote_number)) = 0 then
    v_number := public.next_quote_number();
  else
    v_number := btrim(p_quote_number);
  end if;

  if length(v_number) > 40 then
    raise exception '見積番号は40文字以内にしてください';
  end if;

  if p_id is null then
    insert into public.quotes (
      quote_number, customer_id, contact_id, subject,
      issued_on, valid_until, status, notes
    ) values (
      v_number,
      p_customer_id,
      p_contact_id,
      btrim(p_subject),
      p_issued_on,
      p_valid_until,
      p_status,
      nullif(btrim(coalesce(p_notes, '')), '')
    )
    returning id into v_quote_id;
  else
    update public.quotes
    set
      quote_number = v_number,
      customer_id = p_customer_id,
      contact_id = p_contact_id,
      subject = btrim(p_subject),
      issued_on = p_issued_on,
      valid_until = p_valid_until,
      status = p_status,
      notes = nullif(btrim(coalesce(p_notes, '')), '')
    where id = p_id
    returning id into v_quote_id;

    if v_quote_id is null then
      raise exception '見積が見つかりません';
    end if;

    delete from public.quote_lines where quote_id = p_id;
  end if;

  for v_line in select value from jsonb_array_elements(p_lines)
  loop
    v_line_no := v_line_no + 1;
    v_name := btrim(coalesce(v_line->>'name', ''));
    if v_name = '' then
      raise exception '%行目の品名を入力してください', v_line_no;
    end if;
    if length(v_name) > 200 then
      raise exception '%行目の品名は200文字以内にしてください', v_line_no;
    end if;

    begin
      v_quantity := (v_line->>'quantity')::numeric;
      v_price := (v_line->>'unitPrice')::numeric;
      v_tax := coalesce((v_line->>'taxRate')::numeric, 10);
    exception
      when invalid_text_representation then
        raise exception '%行目の数量・単価・税率が正しくありません', v_line_no;
    end;

    if v_quantity is null or v_quantity <= 0 or v_quantity > 9999999.99 then
      raise exception '%行目の数量は0より大きく、9999999.99以下にしてください', v_line_no;
    end if;
    if v_price is null or v_price < 0 or v_price > 99999999999999 then
      raise exception '%行目の単価は0以上にしてください', v_line_no;
    end if;
    if v_tax < 0 or v_tax > 100 then
      raise exception '%行目の税率は0から100の間にしてください', v_line_no;
    end if;

    v_unit := nullif(btrim(coalesce(v_line->>'unit', '')), '');
    if v_unit is null then
      v_unit := '式';
    end if;
    if length(v_unit) > 20 then
      raise exception '%行目の単位は20文字以内にしてください', v_line_no;
    end if;

    v_note := nullif(btrim(coalesce(v_line->>'note', '')), '');
    if v_note is not null and length(v_note) > 500 then
      raise exception '%行目のメモは500文字以内にしてください', v_line_no;
    end if;

    v_product_raw := btrim(coalesce(v_line->>'productId', ''));
    if v_product_raw = '' then
      v_product := null;
    else
      begin
        v_product := v_product_raw::uuid;
      exception
        when invalid_text_representation then
          raise exception '%行目の商品が正しくありません', v_line_no;
      end;
    end if;

    insert into public.quote_lines (
      quote_id, product_id, line_no, name, quantity, unit, unit_price, tax_rate, note
    ) values (
      v_quote_id,
      v_product,
      v_line_no,
      v_name,
      v_quantity,
      v_unit,
      round(v_price, 0),
      v_tax,
      v_note
    );
  end loop;

  return v_quote_id;
exception
  when unique_violation then
    raise exception '同じ見積番号がすでにあります';
  when foreign_key_violation then
    raise exception '取引先・担当者・商品のいずれかが見つかりません';
end;
$$;

alter table public.customers enable row level security;
alter table public.contacts enable row level security;
alter table public.products enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_lines enable row level security;

create policy customers_anon_all on public.customers
  for all to anon, authenticated using (true) with check (true);
create policy contacts_anon_all on public.contacts
  for all to anon, authenticated using (true) with check (true);
create policy products_anon_all on public.products
  for all to anon, authenticated using (true) with check (true);
create policy quotes_anon_all on public.quotes
  for all to anon, authenticated using (true) with check (true);
create policy quote_lines_anon_all on public.quote_lines
  for all to anon, authenticated using (true) with check (true);

revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.quotes_contact_matches_customer() from public, anon, authenticated;

grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.customers, public.contacts, public.products, public.quotes, public.quote_lines to anon, authenticated;
grant select on public.quote_summaries to anon, authenticated;
grant usage, select on sequence public.quote_number_seq to anon, authenticated;
grant execute on function public.next_quote_number() to anon, authenticated;
grant execute on function public.save_quote(uuid, text, uuid, uuid, text, date, date, text, text, jsonb) to anon, authenticated;

comment on table public.customers is '取引先';
comment on table public.contacts is '取引先の担当者';
comment on table public.products is '商品';
comment on table public.quotes is '見積';
comment on table public.quote_lines is '見積明細';
