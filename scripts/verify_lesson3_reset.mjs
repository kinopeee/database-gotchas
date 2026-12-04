#!/usr/bin/env node
import fs from 'node:fs';
import postgres from 'postgres';

const outFile = process.argv[2];
if (!process.env.SUPABASE_DB_URL) {
  console.error('Usage: SUPABASE_DB_URL=... node scripts/verify_lesson3_reset.mjs [output.json]');
  process.exit(2);
}

const sql = postgres(process.env.SUPABASE_DB_URL, { prepare: false, ssl: 'require', max: 1 });
try {
  const [product] = await sql`
    select id, name, price, stock
    from public.products
    where name = 'Inventory Race Widget'
  `;
  const [orderTotals] = await sql`
    with target as (
      select id from public.products where name = 'Inventory Race Widget'
    ), experiment_orders as (
      select distinct oi.order_id as id
      from public.order_items oi
      join target t on t.id = oi.product_id
      union
      select o.id
      from public.orders o
      join public.customers c on c.id = o.customer_id
      where c.email ~ '^buyer(0[1-9]|[12][0-9]|30)@example\\.com$'
    )
    select count(experiment_orders.id)::integer as order_count,
           coalesce((select sum(oi.quantity)
                     from public.order_items oi
                     join target t on t.id = oi.product_id), 0)::integer as committed_qty
    from experiment_orders
  `;
  const functions = await sql`
    select p.proname
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in ('buy_product', 'purchase_product', 'create_order', 'decrement_stock')
    order by p.proname
  `;
  const constraints = await sql`
    select conname
    from pg_constraint
    where conrelid = 'public.products'::regclass
      and conname = 'products_stock_nonnegative'
  `;
  const migrations = await sql`
    select version, name
    from supabase_migrations.schema_migrations
    order by version
  `;
  const baselineMigrations = new Set(['20261129103439 secure_demo_access_final']);
  const experimentalMigrations = migrations.filter((row) => !baselineMigrations.has(`${row.version} ${row.name}`));
  const checks = {
    product_exists: !!product,
    stock_is_10: product?.stock === 10,
    price_is_1000: Number(product?.price) === 1000,
    experiment_order_count_is_zero: Number(orderTotals?.order_count) === 0,
    experiment_committed_qty_is_zero: Number(orderTotals?.committed_qty) === 0,
    experiment_functions_absent: functions.length === 0,
    stock_check_absent: constraints.length === 0,
    experimental_migration_rows_absent: experimentalMigrations.length === 0,
  };
  const result = {
    generated_at: new Date().toISOString(),
    passed: Object.values(checks).every(Boolean),
    checks,
    product: product ? { ...product, id: Number(product.id), price: Number(product.price) } : null,
    order_totals: {
      order_count: Number(orderTotals?.order_count ?? 0),
      committed_qty: Number(orderTotals?.committed_qty ?? 0),
    },
    functions: functions.map((row) => row.proname),
    constraints: constraints.map((row) => row.conname),
    migrations,
    experimental_migrations: experimentalMigrations,
  };
  const text = JSON.stringify(result, null, 2) + '\n';
  if (outFile) fs.writeFileSync(outFile, text);
  console.log(text);
  process.exit(result.passed ? 0 : 1);
} finally {
  await sql.end();
}
