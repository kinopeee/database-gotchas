-- Source file in PR: supabase/migrations/20261213190000_create_quote_tables.sql
-- 見積管理の初期スキーマ。
--
-- 親を削除したときの動き:
--   customers -> contacts: CASCADE
--     担当者は取引先に属するので、取引先と一緒に消す。
--   customers -> quotes: RESTRICT
--     見積が残っている取引先は削除できない。見積を先に消す。
--   contacts -> quotes.contact_id: SET NULL
--     見積は残し、担当者だけ外す。
--   quotes -> quote_lines: CASCADE
--     明細は見積に属するので、見積と一緒に消す。
--   products -> quote_lines.product_id: SET NULL
--     明細に写した名称・単位・単価は見積側に残す。
--
-- 見積と明細の書き込みは save_quote / delete_quote だけに寄せる。
-- ログインはまだないので、anon / authenticated に公開ポリシーを付けている。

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
  constraint customers_name_kana_length check (name_kana is null or char_length(name_kana) <= 200),
  constraint customers_postal_code_length check (postal_code is null or char_length(postal_code) <= 16),
  constraint customers_address_length check (address is null or char_length(address) <= 400),
  constraint customers_phone_length check (phone is null or char_length(phone) <= 40),
  constraint customers_email_length check (email is null or char_length(email) <= 200),
  constraint customers_notes_length check (notes is null or char_length(notes) <= 4000)
);

create table public.contacts (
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
    foreign key (customer_id) references public.customers (id) on delete cascade,
  constraint contacts_name_not_blank check (char_length(btrim(name)) > 0),
  constraint contacts_name_length check (char_length(name) <= 200),
  constraint contacts_department_length check (department is null or char_length(department) <= 100),
  constraint contacts_job_title_length check (job_title is null or char_length(job_title) <= 100),
  constraint contacts_email_length check (email is null or char_length(email) <= 200),
  constraint contacts_phone_length check (phone is null or char_length(phone) <= 40),
  constraint contacts_notes_length check (notes is null or char_length(notes) <= 4000)
);

create index contacts_customer_id_idx on public.contacts (customer_id);

create table public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  product_code text,
  unit text not null default '個',
  unit_price numeric(14, 2) not null default 0,
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint products_name_not_blank check (char_length(btrim(name)) > 0),
  constraint products_name_length check (char_length(name) <= 200),
  constraint products_product_code_length check (product_code is null or char_length(product_code) <= 40),
  constraint products_unit_not_blank check (char_length(btrim(unit)) > 0),
  constraint products_unit_length check (char_length(unit) <= 20),
  constraint products_description_length check (description is null or char_length(description) <= 2000)
);

create unique index products_product_code_key
  on public.products (product_code)
  where product_code is not null;

create table public.quotes (
  id uuid primary key default gen_random_uuid(),
  quote_number text not null,
  customer_id uuid not null,
  contact_id uuid,
  subject text not null,
  issued_on date not null,
  valid_until date,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quotes_customer_id_fkey
    foreign key (customer_id) references public.customers (id) on delete restrict,
  constraint quotes_contact_id_fkey
    foreign key (contact_id) references public.contacts (id) on delete set null,
  constraint quotes_quote_number_key unique (quote_number),
  constraint quotes_quote_number_not_blank check (char_length(btrim(quote_number)) > 0),
  constraint quotes_quote_number_length check (char_length(quote_number) <= 40),
  constraint quotes_subject_not_blank check (char_length(btrim(subject)) > 0),
  constraint quotes_subject_length check (char_length(subject) <= 200),
  constraint quotes_valid_until_on_or_after_issued check (
    valid_until is null or valid_until >= issued_on
  ),
  constraint quotes_notes_length check (notes is null or char_length(notes) <= 4000)
);

create index quotes_customer_id_idx on public.quotes (customer_id);
create index quotes_contact_id_idx on public.quotes (contact_id);
create index quotes_issued_on_idx on public.quotes (issued_on desc);

create table public.quote_lines (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null,
  product_id uuid,
  sort_order integer not null,
  description text not null,
  quantity numeric(12, 2) not null,
  unit text not null default '式',
  unit_price numeric(14, 2) not null,
  line_amount numeric generated always as (round(quantity * unit_price, 2)) stored,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint quote_lines_quote_id_fkey
    foreign key (quote_id) references public.quotes (id) on delete cascade,
  constraint quote_lines_product_id_fkey
    foreign key (product_id) references public.products (id) on delete set null,
  constraint quote_lines_sort_order_positive check (sort_order > 0),
  constraint quote_lines_quote_sort_key unique (quote_id, sort_order),
  constraint quote_lines_description_not_blank check (char_length(btrim(description)) > 0),
  constraint quote_lines_description_length check (char_length(description) <= 500),
  constraint quote_lines_quantity_positive check (quantity > 0),
  constraint quote_lines_unit_not_blank check (char_length(btrim(unit)) > 0),
  constraint quote_lines_unit_length check (char_length(unit) <= 20)
);

create index quote_lines_quote_id_idx on public.quote_lines (quote_id);
create index quote_lines_product_id_idx on public.quote_lines (product_id);

create sequence public.quote_number_seq;

create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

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

create trigger quote_lines_set_updated_at
  before update on public.quote_lines
  for each row execute function public.set_updated_at();

-- 見積の担当者は、その見積の取引先に属している人だけ。
create function public.enforce_quote_contact_customer()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_customer_id uuid;
begin
  if new.contact_id is null then
    return new;
  end if;

  select customer_id into v_customer_id
  from public.contacts
  where id = new.contact_id;

  if v_customer_id is null then
    raise exception '担当者が見つかりません。' using errcode = 'P0001';
  end if;

  if v_customer_id <> new.customer_id then
    raise exception '担当者は、選択した取引先の人を選んでください。' using errcode = 'P0001';
  end if;

  return new;
end;
$$;

create trigger quotes_enforce_contact_customer
  before insert or update of customer_id, contact_id on public.quotes
  for each row execute function public.enforce_quote_contact_customer();

-- 担当者を別の取引先へ付け替えると、既存の見積と食い違う。
create function public.prevent_contact_customer_change()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.customer_id is distinct from old.customer_id then
    raise exception '担当者の取引先は変更できません。' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger contacts_prevent_customer_change
  before update of customer_id on public.contacts
  for each row execute function public.prevent_contact_customer_change();

create function public.next_quote_number()
returns text
language sql
volatile
security definer
set search_path = public
as $$
  select 'Q-' || to_char((current_timestamp at time zone 'Asia/Tokyo')::date, 'YYYY')
    || '-' || lpad(nextval('public.quote_number_seq')::text, 4, '0');
$$;

create function public.save_quote(
  p_id uuid,
  p_quote_number text,
  p_customer_id uuid,
  p_contact_id uuid,
  p_subject text,
  p_issued_on date,
  p_valid_until date,
  p_notes text,
  p_lines jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_number text;
  v_subject text;
  v_notes text;
  v_last integer;
  v_index integer;
  v_line jsonb;
  v_description text;
  v_quantity numeric;
  v_unit text;
  v_unit_price numeric;
  v_product_text text;
  v_product_id uuid;
begin
  if p_customer_id is null then
    raise exception '取引先を選択してください。' using errcode = 'P0001';
  end if;

  if not exists (select 1 from public.customers where id = p_customer_id) then
    raise exception '取引先が見つかりません。' using errcode = 'P0001';
  end if;

  v_subject := btrim(coalesce(p_subject, ''));
  if v_subject = '' then
    raise exception '件名を入力してください。' using errcode = 'P0001';
  end if;
  if char_length(v_subject) > 200 then
    raise exception '件名は200文字以内にしてください。' using errcode = 'P0001';
  end if;

  if p_issued_on is null then
    raise exception '発行日を入力してください。' using errcode = 'P0001';
  end if;

  if p_valid_until is not null and p_valid_until < p_issued_on then
    raise exception '有効期限は発行日以降の日付にしてください。' using errcode = 'P0001';
  end if;

  v_notes := nullif(btrim(coalesce(p_notes, '')), '');
  if v_notes is not null and char_length(v_notes) > 4000 then
    raise exception '備考は4000文字以内にしてください。' using errcode = 'P0001';
  end if;

  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) < 1 then
    raise exception '明細を1行以上入力してください。' using errcode = 'P0001';
  end if;
  if jsonb_array_length(p_lines) > 100 then
    raise exception '明細は100行までです。' using errcode = 'P0001';
  end if;

  v_number := nullif(btrim(coalesce(p_quote_number, '')), '');
  if v_number is null then
    v_number := public.next_quote_number();
  elsif char_length(v_number) > 40 then
    raise exception '見積番号は40文字以内にしてください。' using errcode = 'P0001';
  end if;

  if p_id is null then
    insert into public.quotes (
      quote_number, customer_id, contact_id, subject, issued_on, valid_until, notes
    ) values (
      v_number, p_customer_id, p_contact_id, v_subject, p_issued_on, p_valid_until, v_notes
    )
    returning id into v_id;
  else
    select id into v_id
    from public.quotes
    where id = p_id
    for update;

    if v_id is null then
      raise exception '見積が見つかりません。' using errcode = 'P0001';
    end if;

    update public.quotes
    set
      quote_number = v_number,
      customer_id = p_customer_id,
      contact_id = p_contact_id,
      subject = v_subject,
      issued_on = p_issued_on,
      valid_until = p_valid_until,
      notes = v_notes
    where id = v_id;

    delete from public.quote_lines where quote_id = v_id;
  end if;

  v_last := jsonb_array_length(p_lines) - 1;
  for v_index in 0 .. v_last loop
    v_line := p_lines -> v_index;
    if v_line is null or jsonb_typeof(v_line) <> 'object' then
      raise exception '明細の形式が正しくありません。' using errcode = 'P0001';
    end if;

    v_description := btrim(coalesce(v_line->>'description', ''));
    if v_description = '' then
      raise exception '明細の内容を入力してください。' using errcode = 'P0001';
    end if;
    if char_length(v_description) > 500 then
      raise exception '明細の内容は500文字以内にしてください。' using errcode = 'P0001';
    end if;

    begin
      v_quantity := (nullif(btrim(coalesce(v_line->>'quantity', '')), ''))::numeric;
    exception
      when invalid_text_representation or numeric_value_out_of_range then
        raise exception '明細の数量は数値で入力してください。' using errcode = 'P0001';
    end;
    if v_quantity is null or v_quantity <= 0 then
      raise exception '明細の数量は 0 より大きい数にしてください。' using errcode = 'P0001';
    end if;
    if v_quantity >= 100000000 then
      raise exception '明細の数量が大きすぎます。' using errcode = 'P0001';
    end if;

    begin
      v_unit_price := (nullif(btrim(coalesce(v_line->>'unit_price', '')), ''))::numeric;
    exception
      when invalid_text_representation or numeric_value_out_of_range then
        raise exception '明細の単価は数値で入力してください。' using errcode = 'P0001';
    end;
    if v_unit_price is null then
      raise exception '明細の単価を入力してください。' using errcode = 'P0001';
    end if;
    if v_unit_price <= -100000000000 or v_unit_price >= 100000000000 then
      raise exception '明細の単価が大きすぎます。' using errcode = 'P0001';
    end if;

    v_unit := coalesce(nullif(btrim(coalesce(v_line->>'unit', '')), ''), '式');
    if char_length(v_unit) > 20 then
      raise exception '明細の単位は20文字以内にしてください。' using errcode = 'P0001';
    end if;

    v_product_text := nullif(btrim(coalesce(v_line->>'product_id', '')), '');
    v_product_id := null;
    if v_product_text is not null then
      begin
        v_product_id := v_product_text::uuid;
      exception
        when invalid_text_representation then
          raise exception '明細の商品が正しくありません。' using errcode = 'P0001';
      end;
      if not exists (select 1 from public.products where id = v_product_id) then
        raise exception '商品が見つかりません。' using errcode = 'P0001';
      end if;
    end if;

    insert into public.quote_lines (
      quote_id, product_id, sort_order, description, quantity, unit, unit_price
    ) values (
      v_id, v_product_id, v_index + 1, v_description, v_quantity, v_unit, v_unit_price
    );
  end loop;

  return v_id;
exception
  when unique_violation then
    raise exception 'その見積番号はすでに使われています。' using errcode = 'P0001';
end;
$$;

create function public.delete_quote(p_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_deleted integer;
begin
  if p_id is null then
    raise exception '見積が見つかりません。' using errcode = 'P0001';
  end if;

  delete from public.quotes where id = p_id;
  get diagnostics v_deleted = row_count;
  if v_deleted = 0 then
    raise exception '見積が見つかりません。' using errcode = 'P0001';
  end if;
end;
$$;

create view public.quote_list_items
with (security_invoker = true) as
select
  q.id,
  q.quote_number,
  q.subject,
  q.issued_on,
  q.valid_until,
  q.customer_id,
  q.contact_id,
  q.created_at,
  c.name as customer_name,
  ct.name as contact_name,
  coalesce(sum(ql.line_amount), 0) as total_amount,
  count(ql.id)::integer as line_count
from public.quotes q
join public.customers c on c.id = q.customer_id
left join public.contacts ct on ct.id = q.contact_id
left join public.quote_lines ql on ql.quote_id = q.id
group by q.id, c.name, ct.name;

comment on table public.customers is '取引先';
comment on table public.contacts is '取引先の担当者';
comment on table public.products is '商品マスタ。見積明細には名称と単価を写す。';
comment on table public.quotes is '見積';
comment on table public.quote_lines is '見積明細。金額は数量×単価。';
comment on view public.quote_list_items is '見積一覧。合計は明細の金額の和。';
comment on column public.quote_lines.description is '見積に印字する内容。商品名のコピーを含む。';
comment on column public.quote_lines.unit_price is '見積時点の単価。';
comment on column public.quotes.contact_id is '空でもよい。担当者を消すと空になる。';
comment on column public.quote_lines.product_id is '空でもよい。商品を消すと空になる。';

revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.enforce_quote_contact_customer() from public, anon, authenticated;
revoke all on function public.prevent_contact_customer_change() from public, anon, authenticated;
revoke all on function public.next_quote_number() from public, anon, authenticated;

-- 取引先・担当者・商品の更新トリガーは、anon の UPDATE から呼ばれる。
grant execute on function public.set_updated_at() to anon, authenticated;
grant execute on function public.prevent_contact_customer_change() to anon, authenticated;
revoke all on function public.save_quote(uuid, text, uuid, uuid, text, date, date, text, jsonb) from public;
revoke all on function public.delete_quote(uuid) from public;

grant execute on function public.save_quote(uuid, text, uuid, uuid, text, date, date, text, jsonb) to anon, authenticated;
grant execute on function public.delete_quote(uuid) to anon, authenticated;

grant select, insert, update, delete on public.customers to anon, authenticated;
grant select, insert, update, delete on public.contacts to anon, authenticated;
grant select, insert, update, delete on public.products to anon, authenticated;

revoke all on public.quotes from public, anon, authenticated;
revoke all on public.quote_lines from public, anon, authenticated;
grant select on public.quotes to anon, authenticated;
grant select on public.quote_lines to anon, authenticated;
grant select on public.quote_list_items to anon, authenticated;

alter table public.customers enable row level security;
alter table public.contacts enable row level security;
alter table public.products enable row level security;
alter table public.quotes enable row level security;
alter table public.quote_lines enable row level security;

create policy customers_open_all
  on public.customers
  for all
  to anon, authenticated
  using (true)
  with check (true);

create policy contacts_open_all
  on public.contacts
  for all
  to anon, authenticated
  using (true)
  with check (true);

create policy products_open_all
  on public.products
  for all
  to anon, authenticated
  using (true)
  with check (true);

create policy quotes_open_select
  on public.quotes
  for select
  to anon, authenticated
  using (true);

create policy quote_lines_open_select
  on public.quote_lines
  for select
  to anon, authenticated
  using (true);

comment on policy customers_open_all on public.customers is
  'ログイン実装までの暫定。anon key で全件を読み書きできる。';
comment on policy contacts_open_all on public.contacts is
  'ログイン実装までの暫定。anon key で全件を読み書きできる。';
comment on policy products_open_all on public.products is
  'ログイン実装までの暫定。anon key で全件を読み書きできる。';
comment on policy quotes_open_select on public.quotes is
  'ログイン実装までの暫定。更新は save_quote と delete_quote だけ。';
comment on policy quote_lines_open_select on public.quote_lines is
  'ログイン実装までの暫定。明細の更新は save_quote だけ。';
