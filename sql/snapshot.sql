-- Security state of the demo tables as one JSON document:
-- RLS flags, grants to the client roles, and policies.
--   psql "$SUPABASE_DB_URL" -At -f sql/snapshot.sql > snapshot.json

with t(name) as (
  values ('customers'), ('products'), ('orders'), ('order_items')
)
select jsonb_pretty(jsonb_build_object(
  'rls', (
    select jsonb_object_agg(c.relname, jsonb_build_object(
             'enabled', c.relrowsecurity,
             'forced',  c.relforcerowsecurity))
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relname in (select name from t)
  ),
  'grants', (
    select coalesce(jsonb_agg(jsonb_build_object(
             'table', table_name, 'role', grantee, 'privilege', privilege_type)
           order by table_name, grantee, privilege_type), '[]'::jsonb)
    from information_schema.role_table_grants
    where table_schema = 'public'
      and table_name in (select name from t)
      and grantee in ('anon', 'authenticated')
  ),
  'column_grants', (
    select coalesce(jsonb_agg(jsonb_build_object(
             'table', c.relname, 'column', a.attname, 'role', grantee.rolname, 'privilege', acl.privilege_type)
           order by c.relname, a.attname, grantee.rolname, acl.privilege_type), '[]'::jsonb)
    from pg_attribute a
    join pg_class c on c.oid = a.attrelid
    join pg_namespace n on n.oid = c.relnamespace
    cross join lateral aclexplode(a.attacl) acl
    join pg_roles grantee on grantee.oid = acl.grantee
    where n.nspname = 'public'
      and c.relname in (select name from t)
      and a.attnum > 0
      and not a.attisdropped
      and a.attacl is not null
      and grantee.rolname in ('anon', 'authenticated')
  ),
  'policies', (
    select coalesce(jsonb_agg(jsonb_build_object(
             'table', tablename, 'name', policyname, 'permissive', permissive,
             'cmd', cmd, 'roles', roles, 'using', qual, 'with_check', with_check)
           order by tablename, policyname), '[]'::jsonb)
    from pg_policies
    where schemaname = 'public' and tablename in (select name from t)
  ),
  'other_public_objects', (
    select coalesce(jsonb_agg(jsonb_build_object('name', c.relname, 'kind', c.relkind)
           order by c.relname), '[]'::jsonb)
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind in ('r', 'v', 'm')
      and c.relname not in (select name from t)
  ),
  'public_functions', (
    select coalesce(jsonb_agg(p.proname order by p.proname), '[]'::jsonb)
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
  )
));
