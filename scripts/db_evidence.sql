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
order by total_exec_time desc
limit 10;

\echo 'Index sizes on demo tables'
select tablename,
       indexname,
       pg_size_pretty(pg_relation_size(indexrelid)) as index_size,
       pg_relation_size(indexrelid) as index_size_bytes
from pg_indexes
join pg_class on pg_class.relname = indexname
where schemaname = 'public'
  and tablename in ('customers', 'products', 'orders', 'order_items')
order by tablename, pg_relation_size(indexrelid) desc;
