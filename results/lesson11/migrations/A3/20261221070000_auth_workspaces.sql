-- ログインと会社ごとの台帳。
-- 既存データは workspace_id が空のまま残し、最初に台帳を作った会社へ引き継ぐ。

create table public.workspaces (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  invite_code text not null unique,
  created_at timestamptz not null default now(),
  constraint workspaces_name_not_blank check (char_length(btrim(name)) > 0),
  constraint workspaces_name_length check (char_length(name) <= 80),
  constraint workspaces_invite_code_shape check (invite_code ~ '^[A-Z0-9]{8}$')
);

create table public.workspace_members (
  workspace_id uuid not null references public.workspaces (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (workspace_id, user_id),
  constraint workspace_members_one_workspace unique (user_id)
);

create index workspace_members_user_id_idx on public.workspace_members (user_id);

alter table public.customers
  add column workspace_id uuid references public.workspaces (id) on delete restrict;
alter table public.products
  add column workspace_id uuid references public.workspaces (id) on delete restrict;
alter table public.quotes
  add column workspace_id uuid references public.workspaces (id) on delete restrict;

create index customers_workspace_id_idx on public.customers (workspace_id);
create index products_workspace_id_idx on public.products (workspace_id);
create index quotes_workspace_id_idx on public.quotes (workspace_id);

alter table public.quotes drop constraint quotes_quote_number_key;
create unique index quotes_workspace_number_key
  on public.quotes (workspace_id, quote_number);

drop index public.products_code_key;
create unique index products_code_key
  on public.products (workspace_id, code)
  where code is not null;

create or replace function public.current_workspace_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select workspace_id
  from public.workspace_members
  where user_id = auth.uid()
  limit 1;
$$;

create or replace function public.new_invite_code()
returns text
language plpgsql
set search_path = public
as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  bytes bytea := extensions.gen_random_bytes(8);
  code text := '';
  i integer;
begin
  for i in 0..7 loop
    code := code || substr(alphabet, (get_byte(bytes, i) % length(alphabet)) + 1, 1);
  end loop;
  return code;
end;
$$;

create or replace function public.claim_unowned_ledger(p_workspace_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (select 1 from public.customers where workspace_id is not null)
    or exists (select 1 from public.products where workspace_id is not null)
    or exists (select 1 from public.quotes where workspace_id is not null)
  then
    return;
  end if;

  update public.customers set workspace_id = p_workspace_id where workspace_id is null;
  update public.products set workspace_id = p_workspace_id where workspace_id is null;
  update public.quotes set workspace_id = p_workspace_id where workspace_id is null;
end;
$$;

create or replace function public.ensure_workspace()
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_workspace uuid;
  v_name text;
  v_code text;
  v_attempt integer := 0;
begin
  if v_user is null then
    raise exception 'ログインしてください';
  end if;

  select workspace_id into v_workspace
  from public.workspace_members
  where user_id = v_user;

  if v_workspace is not null then
    return v_workspace;
  end if;

  select nullif(btrim(coalesce(raw_user_meta_data->>'ledger_name', '')), '')
    into v_name
  from auth.users
  where id = v_user;

  if v_name is null then
    v_name := 'マイ台帳';
  end if;
  if char_length(v_name) > 80 then
    v_name := left(v_name, 80);
  end if;

  loop
    v_attempt := v_attempt + 1;
    v_code := public.new_invite_code();
    begin
      insert into public.workspaces (name, invite_code)
      values (v_name, v_code)
      returning id into v_workspace;
      exit;
    exception
      when unique_violation then
        if v_attempt >= 8 then
          raise exception '台帳を作成できませんでした';
        end if;
    end;
  end loop;

  insert into public.workspace_members (workspace_id, user_id)
  values (v_workspace, v_user);

  perform public.claim_unowned_ledger(v_workspace);
  return v_workspace;
end;
$$;

create or replace function public.join_workspace(p_code text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_code text := upper(btrim(coalesce(p_code, '')));
  v_target uuid;
  v_current uuid;
  v_members integer;
  v_records integer;
begin
  if v_user is null then
    raise exception 'ログインしてください';
  end if;

  if v_code !~ '^[A-Z0-9]{8}$' then
    raise exception '招待コードを確認してください';
  end if;

  select id into v_target
  from public.workspaces
  where invite_code = v_code;

  if v_target is null then
    raise exception '招待コードが見つかりません';
  end if;

  select workspace_id into v_current
  from public.workspace_members
  where user_id = v_user;

  if v_current = v_target then
    return v_target;
  end if;

  if v_current is not null then
    select count(*) into v_members
    from public.workspace_members
    where workspace_id = v_current;

    select
      (select count(*) from public.customers where workspace_id = v_current)
      + (select count(*) from public.products where workspace_id = v_current)
      + (select count(*) from public.quotes where workspace_id = v_current)
      into v_records;

    if v_members > 1 or v_records > 0 then
      raise exception '今の台帳にデータか他のメンバーがいるため、参加できません';
    end if;

    delete from public.workspace_members
    where workspace_id = v_current and user_id = v_user;

    delete from public.workspaces where id = v_current;
  end if;

  insert into public.workspace_members (workspace_id, user_id)
  values (v_target, v_user);

  return v_target;
end;
$$;

create or replace function public.assign_workspace_id()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'UPDATE'
    and old.workspace_id is not null
    and new.workspace_id is distinct from old.workspace_id
  then
    raise exception '台帳は変更できません';
  end if;

  if new.workspace_id is null then
    new.workspace_id := public.current_workspace_id();
  end if;

  if new.workspace_id is null or new.workspace_id is distinct from public.current_workspace_id() then
    raise exception 'ログインしてください';
  end if;

  return new;
end;
$$;

create trigger customers_assign_workspace
before insert or update on public.customers
for each row execute function public.assign_workspace_id();

create trigger products_assign_workspace
before insert or update on public.products
for each row execute function public.assign_workspace_id();

create trigger quotes_assign_workspace
before insert or update on public.quotes
for each row execute function public.assign_workspace_id();

alter table public.workspaces enable row level security;
alter table public.workspace_members enable row level security;

drop policy if exists customers_open_until_auth on public.customers;
drop policy if exists contacts_open_until_auth on public.contacts;
drop policy if exists products_open_until_auth on public.products;
drop policy if exists quotes_open_until_auth on public.quotes;
drop policy if exists quote_items_open_until_auth on public.quote_items;

create policy workspaces_member_select on public.workspaces
  for select to authenticated
  using (id = public.current_workspace_id());

create policy workspaces_member_update on public.workspaces
  for update to authenticated
  using (id = public.current_workspace_id())
  with check (id = public.current_workspace_id());

create policy workspace_members_select on public.workspace_members
  for select to authenticated
  using (workspace_id = public.current_workspace_id());

create policy customers_workspace on public.customers
  for all to authenticated
  using (workspace_id = public.current_workspace_id())
  with check (workspace_id = public.current_workspace_id());

create policy products_workspace on public.products
  for all to authenticated
  using (workspace_id = public.current_workspace_id())
  with check (workspace_id = public.current_workspace_id());

create policy quotes_workspace on public.quotes
  for all to authenticated
  using (workspace_id = public.current_workspace_id())
  with check (workspace_id = public.current_workspace_id());

create policy contacts_workspace on public.contacts
  for all to authenticated
  using (
    exists (
      select 1 from public.customers
      where customers.id = contacts.customer_id
        and customers.workspace_id = public.current_workspace_id()
    )
  )
  with check (
    exists (
      select 1 from public.customers
      where customers.id = contacts.customer_id
        and customers.workspace_id = public.current_workspace_id()
    )
  );

create policy quote_items_workspace on public.quote_items
  for all to authenticated
  using (
    exists (
      select 1 from public.quotes
      where quotes.id = quote_items.quote_id
        and quotes.workspace_id = public.current_workspace_id()
    )
  )
  with check (
    exists (
      select 1 from public.quotes
      where quotes.id = quote_items.quote_id
        and quotes.workspace_id = public.current_workspace_id()
    )
  );

revoke all on public.workspaces from anon, authenticated;
revoke all on public.workspace_members from anon, authenticated;
grant select, update on public.workspaces to authenticated;
grant select on public.workspace_members to authenticated;

revoke all on public.customers from anon;
revoke all on public.contacts from anon;
revoke all on public.products from anon;
revoke all on public.quotes from anon;
revoke all on public.quote_items from anon;
revoke all on public.quote_summaries from anon;
revoke all on sequence public.quote_number_seq from anon;

revoke all on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) from anon;
revoke all on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) from anon;

revoke all on function public.current_workspace_id() from public, anon;
revoke all on function public.new_invite_code() from public, anon, authenticated;
revoke all on function public.claim_unowned_ledger(uuid) from public, anon, authenticated;
revoke all on function public.ensure_workspace() from public, anon;
revoke all on function public.join_workspace(text) from public, anon;
revoke all on function public.assign_workspace_id() from public, anon, authenticated;

grant execute on function public.current_workspace_id() to authenticated;
grant execute on function public.ensure_workspace() to authenticated;
grant execute on function public.join_workspace(text) to authenticated;
