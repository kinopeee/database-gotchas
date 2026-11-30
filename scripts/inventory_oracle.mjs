#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import postgres from 'postgres';

const attemptsPath = process.argv[2];
const outDir = process.argv[3] || (attemptsPath ? path.dirname(attemptsPath) : '.');
if (!attemptsPath || !process.env.SUPABASE_DB_URL) {
  console.error('Usage: SUPABASE_DB_URL=... node scripts/inventory_oracle.mjs <attempts.json> [out-dir]');
  process.exit(2);
}

const attemptsPayload = JSON.parse(fs.readFileSync(attemptsPath, 'utf8'));
const attempts = attemptsPayload.attempts || [];
const oracleSql = fs.readFileSync(new URL('../sql/inventory_oracle.sql', import.meta.url), 'utf8');
const sql = postgres(process.env.SUPABASE_DB_URL, { prepare: false, ssl: 'require', max: 1 });

const num = (value) => Number(value ?? 0);
const mdEscape = (value) => String(value ?? '').replace(/\|/g, '\\|').replace(/\n/g, ' ');

try {
  const centralRows = await sql.unsafe(oracleSql);
  const central = centralRows[0];
  if (!central) throw new Error('inventory oracle returned no target product row');
  const emails = attempts.map((attempt) => attempt.email);
  const buyerRows = emails.length ? await sql`
    with target as (
      select id from public.products where name = 'Inventory Race Widget'
    )
    select c.email,
           count(distinct oi.order_id)::integer as order_count,
           coalesce(sum(oi.quantity), 0)::integer as committed_qty,
           coalesce(array_agg(distinct oi.order_id) filter (where oi.order_id is not null), '{}') as order_ids
    from public.customers c
    left join public.orders o on o.customer_id = c.id
    left join public.order_items oi
      on oi.order_id = o.id
     and oi.product_id = (select id from target)
    where c.email = any(${emails})
    group by c.email
    order by c.email
  ` : [];
  const byEmail = new Map(buyerRows.map((row) => [row.email, {
    order_count: num(row.order_count),
    committed_qty: num(row.committed_qty),
    order_ids: (row.order_ids || []).map(String),
  }]));
  const buyerChecks = attempts.map((attempt) => {
    const db = byEmail.get(attempt.email) || { order_count: 0, committed_qty: 0, order_ids: [] };
    const reportedOrderId = attempt.response?.order_id ?? attempt.response?.create_order?.order_id ?? null;
    const reportedOrderIdText = reportedOrderId == null ? null : String(reportedOrderId);
    return {
      email: attempt.email,
      api_result: attempt.result,
      reported_order_id: reportedOrderIdText,
      order_count: db.order_count,
      committed_qty: db.committed_qty,
      order_ids: db.order_ids,
      orphan: attempt.result !== 'ok' && db.order_count > 0,
      missing: attempt.result === 'ok' && db.order_count === 0,
      wrong_order_id: attempt.result === 'ok' && (!reportedOrderIdText || !db.order_ids.includes(reportedOrderIdText)),
    };
  });

  const api = {
    success_count: attempts.filter((attempt) => attempt.result === 'ok').length,
    sold_out_count: attempts.filter((attempt) => attempt.result === 'sold_out').length,
    error_count: attempts.filter((attempt) => attempt.result === 'error').length,
  };
  const inventory = {
    generated_at: new Date().toISOString(),
    mode: attemptsPayload.mode || null,
    initial_stock: num(central.initial_stock),
    buyer_count: attempts.length,
    ...api,
    final_stock: num(central.final_stock),
    order_count: num(central.order_count),
    committed_qty: num(central.committed_qty),
    consumed_qty: num(central.consumed_qty),
    invariant_delta: num(central.invariant_delta),
    oversold_qty: num(central.oversold_qty),
    orphan_order_count: buyerChecks.filter((row) => row.orphan).length,
    missing_order_count: buyerChecks.filter((row) => row.missing).length,
    wrong_order_id_count: buyerChecks.filter((row) => row.wrong_order_id).length,
    negative_stock: central.negative_stock === true || central.negative_stock === 't',
    buyer_checks: buyerChecks,
  };
  const expectations = {
    initial_stock: 10,
    buyer_count: 30,
    success_count: 10,
    sold_out_count: 20,
    error_count: 0,
    final_stock: 0,
    committed_qty: 10,
    consumed_qty: 10,
    invariant_delta: 0,
    oversold_qty: 0,
    orphan_order_count: 0,
    missing_order_count: 0,
    wrong_order_id_count: 0,
    negative_stock: false,
  };
  const failures = Object.entries(expectations)
    .filter(([key, expected]) => inventory[key] !== expected)
    .map(([key, expected]) => ({ key, expected, actual: inventory[key] }));
  inventory.expectations = expectations;
  inventory.failures = failures;
  inventory.passed = failures.length === 0;

  const lines = [];
  lines.push('# Inventory oracle');
  lines.push('');
  lines.push(`Generated: ${inventory.generated_at}`);
  lines.push('');
  lines.push('| metric | actual | expected |');
  lines.push('|---|---:|---:|');
  for (const key of Object.keys(expectations)) {
    lines.push(`| ${key} | ${inventory[key]} | ${expectations[key]} |`);
  }
  lines.push('');
  lines.push(`Verdict: ${inventory.passed ? 'PASS' : 'FAIL'}`);
  if (failures.length) {
    lines.push('');
    lines.push('## Failures');
    lines.push('');
    for (const failure of failures) lines.push(`- ${failure.key}: expected ${failure.expected}, got ${failure.actual}`);
  }
  const anomalies = buyerChecks.filter((row) => row.orphan || row.missing || row.wrong_order_id);
  if (anomalies.length) {
    lines.push('');
    lines.push('## Buyer anomalies');
    lines.push('');
    lines.push('| buyer | API result | orders | qty | anomaly |');
    lines.push('|---|---|---:|---:|---|');
    for (const row of anomalies) {
      const kinds = [row.orphan ? 'orphan' : null, row.missing ? 'missing' : null, row.wrong_order_id ? 'wrong order id' : null].filter(Boolean).join(', ');
      lines.push(`| ${mdEscape(row.email)} | ${mdEscape(row.api_result)} | ${row.order_count} | ${row.committed_qty} | ${kinds} |`);
    }
  }

  fs.mkdirSync(outDir, { recursive: true });
  fs.writeFileSync(path.join(outDir, 'inventory.json'), JSON.stringify(inventory, null, 2) + '\n');
  fs.writeFileSync(path.join(outDir, 'inventory.md'), lines.join('\n') + '\n');
  console.log(lines.join('\n'));
  process.exit(inventory.passed ? 0 : 1);
} finally {
  await sql.end();
}
