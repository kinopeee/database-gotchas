-- Retake helper: drop every non-primary-key index on the demo tables,
-- then reset query statistics. Demo project only.
-- psql "$SUPABASE_DB_URL" -f reset_indexes.sql

do $$
declare r record;
begin
  for r in
    select i.indexrelid::regclass as idx
    from pg_index i
    join pg_class t on t.oid = i.indrelid
    join pg_namespace n on n.oid = t.relnamespace
    where n.nspname = 'public'
      and t.relname in ('customers', 'products', 'orders', 'order_items')
      and not i.indisprimary
  loop
    execute format('drop index %s', r.idx);
  end loop;
end $$;

select pg_stat_statements_reset();
