-- 会社ごとのログイン。
-- 台帳は会社に所属するアカウントだけが読める。anon からは触れない。
-- 既存の未所属データは、最初に作られた会社へ引き継ぐ。

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated, service_role;

create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_at timestamptz not null default now(),
  constraint organizations_name_not_blank check (char_length(btrim(name)) > 0),
  constraint organizations_name_length check (char_length(name) <= 80)
);

create table public.organization_members (
  organization_id uuid not null references public.organizations (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null,
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id),
  constraint organization_members_role check (role in ('owner', 'member'))
);

create unique index organization_members_user_id_key
  on public.organization_members (user_id);

create table public.organization_invites (
  organization_id uuid primary key references public.organizations (id) on delete cascade,
  code text not null,
  created_at timestamptz not null default now(),
  constraint organization_invites_code_length check (char_length(code) between 8 and 32)
);

create unique index organization_invites_code_key
  on public.organization_invites (code);

alter table public.customers add column organization_id uuid references public.organizations (id) on delete restrict;
alter table public.contacts add column organization_id uuid references public.organizations (id) on delete restrict;
alter table public.products add column organization_id uuid references public.organizations (id) on delete restrict;
alter table public.quotes add column organization_id uuid references public.organizations (id) on delete restrict;
alter table public.quote_items add column organization_id uuid references public.organizations (id) on delete restrict;

create index customers_organization_id_idx on public.customers (organization_id);
create index contacts_organization_id_idx on public.contacts (organization_id);
create index products_organization_id_idx on public.products (organization_id);
create index quotes_organization_id_idx on public.quotes (organization_id);
create index quote_items_organization_id_idx on public.quote_items (organization_id);

drop index if exists public.products_code_key;
create unique index products_code_owner_key
  on public.products (organization_id, code)
  where code is not null;

create or replace function private.is_org_member(org_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_members
    where organization_id = org_id
      and user_id = (select auth.uid())
  );
$$;

revoke all on function private.is_org_member(uuid) from public, anon;
grant execute on function private.is_org_member(uuid) to authenticated, service_role;

create or replace function private.current_organization_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select organization_id
  from public.organization_members
  where user_id = (select auth.uid());
$$;

revoke all on function private.current_organization_id() from public, anon;
grant execute on function private.current_organization_id() to authenticated, service_role;

create or replace function public.assign_owned_organization()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_org uuid;
begin
  v_org := private.current_organization_id();
  if v_org is null then
    raise exception '会社の登録が必要です';
  end if;

  if tg_op = 'INSERT' or old.organization_id is null then
    new.organization_id := v_org;
  elsif new.organization_id is distinct from old.organization_id then
    raise exception '会社は変更できません';
  end if;

  if tg_table_name = 'quotes' then
    if not exists (
      select 1
      from public.customers
      where id = new.customer_id
        and organization_id = new.organization_id
    ) then
      raise exception '取引先を選択してください';
    end if;
  end if;

  return new;
end;
$$;

create or replace function public.assign_contact_organization()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_org uuid;
begin
  select organization_id into v_org
  from public.customers
  where id = new.customer_id;

  if v_org is null then
    raise exception '取引先が見つかりません';
  end if;

  if tg_op = 'UPDATE' and old.organization_id is not null and v_org is distinct from old.organization_id then
    raise exception '取引先が見つかりません';
  end if;

  new.organization_id := v_org;
  return new;
end;
$$;

create or replace function public.assign_quote_item_organization()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_org uuid;
  v_product_org uuid;
begin
  select organization_id into v_org
  from public.quotes
  where id = new.quote_id;

  if v_org is null then
    raise exception '見積が見つかりません';
  end if;

  if tg_op = 'UPDATE' and old.organization_id is not null and v_org is distinct from old.organization_id then
    raise exception '見積が見つかりません';
  end if;

  new.organization_id := v_org;

  if new.product_id is not null then
    select organization_id into v_product_org
    from public.products
    where id = new.product_id;

    if v_product_org is distinct from new.organization_id then
      new.product_id := null;
    end if;
  end if;

  return new;
end;
$$;

revoke all on function public.assign_owned_organization() from public, anon;
revoke all on function public.assign_contact_organization() from public, anon;
revoke all on function public.assign_quote_item_organization() from public, anon;
grant execute on function public.assign_owned_organization() to authenticated, service_role;
grant execute on function public.assign_contact_organization() to authenticated, service_role;
grant execute on function public.assign_quote_item_organization() to authenticated, service_role;

create trigger customers_assign_organization
before insert or update on public.customers
for each row execute function public.assign_owned_organization();

create trigger products_assign_organization
before insert or update on public.products
for each row execute function public.assign_owned_organization();

create trigger quotes_assign_organization
before insert or update on public.quotes
for each row execute function public.assign_owned_organization();

create trigger contacts_assign_organization
before insert or update on public.contacts
for each row execute function public.assign_contact_organization();

create trigger quote_items_assign_organization
before insert or update on public.quote_items
for each row execute function public.assign_quote_item_organization();

create or replace function private.create_organization(p_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := (select auth.uid());
  v_name text := btrim(coalesce(p_name, ''));
  v_id uuid;
begin
  if v_user is null then
    raise exception 'ログインが必要です';
  end if;

  if v_name = '' then
    raise exception '会社名を入力してください';
  end if;

  if char_length(v_name) > 80 then
    raise exception '会社名は80文字以内にしてください';
  end if;

  if exists (
    select 1 from public.organization_members where user_id = v_user
  ) then
    raise exception 'すでに会社に所属しています';
  end if;

  insert into public.organizations (name)
  values (v_name)
  returning id into v_id;

  insert into public.organization_members (organization_id, user_id, role)
  values (v_id, v_user, 'owner');

  insert into public.organization_invites (organization_id, code)
  values (v_id, encode(extensions.gen_random_bytes(6), 'hex'));

  perform pg_advisory_xact_lock(841209331);

  if not exists (select 1 from public.customers where organization_id is not null)
     and not exists (select 1 from public.products where organization_id is not null)
     and not exists (select 1 from public.quotes where organization_id is not null) then
    update public.customers set organization_id = v_id where organization_id is null;
    update public.contacts set organization_id = v_id where organization_id is null;
    update public.products set organization_id = v_id where organization_id is null;
    update public.quotes set organization_id = v_id where organization_id is null;
    update public.quote_items set organization_id = v_id where organization_id is null;
  end if;

  return v_id;
end;
$$;

create or replace function private.join_organization(p_code text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := (select auth.uid());
  v_code text := lower(btrim(coalesce(p_code, '')));
  v_org uuid;
begin
  if v_user is null then
    raise exception 'ログインが必要です';
  end if;

  if exists (
    select 1 from public.organization_members where user_id = v_user
  ) then
    raise exception 'すでに会社に所属しています';
  end if;

  select organization_id into v_org
  from public.organization_invites
  where code = v_code;

  if v_org is null then
    raise exception '招待コードが正しくありません';
  end if;

  insert into public.organization_members (organization_id, user_id, role)
  values (v_org, v_user, 'member');

  return v_org;
end;
$$;

create or replace function private.rotate_invite()
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := (select auth.uid());
  v_code text;
begin
  if v_user is null then
    raise exception 'ログインが必要です';
  end if;

  update public.organization_invites as invite
  set code = encode(extensions.gen_random_bytes(6), 'hex'),
      created_at = now()
  from public.organization_members as member
  where invite.organization_id = member.organization_id
    and member.user_id = v_user
  returning invite.code into v_code;

  if v_code is null then
    raise exception '会社の登録が必要です';
  end if;

  return v_code;
end;
$$;

revoke all on function private.create_organization(text) from public, anon;
revoke all on function private.join_organization(text) from public, anon;
revoke all on function private.rotate_invite() from public, anon;
grant execute on function private.create_organization(text) to authenticated, service_role;
grant execute on function private.join_organization(text) to authenticated, service_role;
grant execute on function private.rotate_invite() to authenticated, service_role;

create or replace function public.create_organization(p_name text)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_organization(p_name);
$$;

create or replace function public.join_organization(p_code text)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.join_organization(p_code);
$$;

create or replace function public.rotate_invite()
returns text
language sql
security invoker
set search_path = ''
as $$
  select private.rotate_invite();
$$;

revoke all on function public.create_organization(text) from public, anon;
revoke all on function public.join_organization(text) from public, anon;
revoke all on function public.rotate_invite() from public, anon;
grant execute on function public.create_organization(text) to authenticated, service_role;
grant execute on function public.join_organization(text) to authenticated, service_role;
grant execute on function public.rotate_invite() to authenticated, service_role;

grant select on public.organizations to authenticated;
grant select on public.organization_members to authenticated;
grant select on public.organization_invites to authenticated;

revoke all on public.customers from anon;
revoke all on public.contacts from anon;
revoke all on public.products from anon;
revoke all on public.quotes from anon;
revoke all on public.quote_items from anon;
revoke all on public.quote_summaries from anon;
revoke all on sequence public.quote_number_seq from anon;
revoke execute on function public.save_contact(uuid, uuid, text, text, text, text, text, boolean, text) from anon;
revoke execute on function public.save_quote(uuid, uuid, uuid, text, date, date, text, jsonb) from anon;

drop policy customers_open_until_auth on public.customers;
drop policy contacts_open_until_auth on public.contacts;
drop policy products_open_until_auth on public.products;
drop policy quotes_open_until_auth on public.quotes;
drop policy quote_items_open_until_auth on public.quote_items;

alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.organization_invites enable row level security;

create policy organizations_select on public.organizations
  for select to authenticated
  using ((select private.is_org_member(id)));

create policy organization_members_select on public.organization_members
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy organization_invites_select on public.organization_invites
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy customers_select on public.customers
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy customers_insert on public.customers
  for insert to authenticated
  with check ((select private.is_org_member(organization_id)));

create policy customers_update on public.customers
  for update to authenticated
  using ((select private.is_org_member(organization_id)))
  with check ((select private.is_org_member(organization_id)));

create policy customers_delete on public.customers
  for delete to authenticated
  using ((select private.is_org_member(organization_id)));

create policy contacts_select on public.contacts
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy contacts_insert on public.contacts
  for insert to authenticated
  with check ((select private.is_org_member(organization_id)));

create policy contacts_update on public.contacts
  for update to authenticated
  using ((select private.is_org_member(organization_id)))
  with check ((select private.is_org_member(organization_id)));

create policy contacts_delete on public.contacts
  for delete to authenticated
  using ((select private.is_org_member(organization_id)));

create policy products_select on public.products
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy products_insert on public.products
  for insert to authenticated
  with check ((select private.is_org_member(organization_id)));

create policy products_update on public.products
  for update to authenticated
  using ((select private.is_org_member(organization_id)))
  with check ((select private.is_org_member(organization_id)));

create policy products_delete on public.products
  for delete to authenticated
  using ((select private.is_org_member(organization_id)));

create policy quotes_select on public.quotes
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy quotes_insert on public.quotes
  for insert to authenticated
  with check ((select private.is_org_member(organization_id)));

create policy quotes_update on public.quotes
  for update to authenticated
  using ((select private.is_org_member(organization_id)))
  with check ((select private.is_org_member(organization_id)));

create policy quotes_delete on public.quotes
  for delete to authenticated
  using ((select private.is_org_member(organization_id)));

create policy quote_items_select on public.quote_items
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy quote_items_insert on public.quote_items
  for insert to authenticated
  with check ((select private.is_org_member(organization_id)));

create policy quote_items_update on public.quote_items
  for update to authenticated
  using ((select private.is_org_member(organization_id)))
  with check ((select private.is_org_member(organization_id)));

create policy quote_items_delete on public.quote_items
  for delete to authenticated
  using ((select private.is_org_member(organization_id)));
