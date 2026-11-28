-- Evidence queries for the demo report. Run with:
-- psql "$SUPABASE_DB_URL" -f scripts/db_evidence.sql

\echo 'Top demo statements by total_exec_time'
select queryid,
       left(query, 220) as query,
       calls,
       round(total_exec_time::numeric, 2) as total_exec_time_ms,
       round(mean_exec_time::numeric, 2) as mean_exec_time_ms,
       rows
from pg_stat_statements
where dbid = (select oid from pg_database where datname = current_database())
  and query ~* '\m(customers|products|orders|order_items)\M'
  and query !~* '\m(pg_catalog|information_schema|pg_stat_statements|pg_indexes)\M'
  and query !~* 'supabase'
  and query !~* '^create[[:space:]]+index'
  and query !~* '^insert[[:space:]]+into'
order by total_exec_time desc
limit 10;

\echo 'Index sizes on demo tables'
select pg_indexes.tablename,
       pg_indexes.indexname,
       pg_size_pretty(pg_relation_size(pg_class.oid)) as index_size,
       pg_relation_size(pg_class.oid) as index_size_bytes
from pg_indexes
join pg_class on pg_class.relname = pg_indexes.indexname
join pg_namespace on pg_namespace.oid = pg_class.relnamespace
  and pg_namespace.nspname = pg_indexes.schemaname
where pg_indexes.schemaname = 'public'
  and pg_indexes.tablename in ('customers', 'products', 'orders', 'order_items')
order by pg_indexes.tablename, pg_relation_size(pg_class.oid) desc;
