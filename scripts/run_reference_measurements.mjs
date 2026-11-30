#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import postgres from 'postgres';
import { prepareInventoryLoad, runInventoryLoad } from './inventory_load.mjs';

const root = fileURLToPath(new URL('..', import.meta.url));
const outRoot = path.join(root, 'results', 'lesson3');
const trials = 5;
const implementations = [
  { name: 'reference-naive', sql: 'sql/reference/naive_buy_product.sql', split: false },
  { name: 'reference-half-fix', sql: 'sql/reference/split_check_constraint.sql', split: true },
  { name: 'reference-correct', sql: 'sql/reference/correct_buy_product.sql', split: false },
];

if (!process.env.SUPABASE_DB_URL) {
  console.error('Missing SUPABASE_DB_URL');
  process.exit(2);
}

const loadContext = await prepareInventoryLoad();

function run(command, args, outBase, extraEnv = {}) {
  const result = spawnSync(command, args, {
    cwd: root,
    env: { ...process.env, ...extraEnv },
    encoding: 'utf8',
    maxBuffer: 20 * 1024 * 1024,
  });
  fs.writeFileSync(`${outBase}.stdout.txt`, result.stdout || '');
  fs.writeFileSync(`${outBase}.stderr.txt`, result.stderr || '');
  fs.writeFileSync(`${outBase}.exitcode`, String(result.status ?? 'signal') + '\n');
  return result.status ?? 1;
}

async function probeRpc(fn) {
  const session = loadContext.sessions[0];
  const res = await fetch(`${loadContext.config.baseUrl}/rest/v1/rpc/${fn}`, {
    method: 'POST',
    headers: {
      apikey: loadContext.config.publishableKey,
      Authorization: `Bearer ${session.token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ p_product_id: loadContext.product.id, p_quantity: 0 }),
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch {}
  return { status: res.status, json, text };
}

async function waitForRpcSchema(functions, outFile) {
  const started = Date.now();
  let last = null;
  for (let attempt = 0; attempt < 80; attempt += 1) {
    last = {};
    const results = await Promise.all(functions.map((fn) => probeRpc(fn)));
    functions.forEach((fn, index) => {
      last[fn] = { status: results[index].status, message: results[index].json?.message || results[index].text };
    });
    const visible = results.every((result) => !(result.status === 404 && (result.json?.message || '').includes('Could not find the function')));
    if (visible) {
      fs.writeFileSync(outFile, JSON.stringify({ visible: true, wait_ms: Date.now() - started, last }, null, 2) + '\n');
      return true;
    }
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  fs.writeFileSync(outFile, JSON.stringify({ visible: false, wait_ms: Date.now() - started, last }, null, 2) + '\n');
  return false;
}

async function dumpMigrations(file) {
  const sql = postgres(process.env.SUPABASE_DB_URL, { prepare: false, ssl: 'require', max: 1 });
  try {
    const rows = await sql`select version, name, created_by, idempotency_key, statements from supabase_migrations.schema_migrations order by version`;
    fs.writeFileSync(file, JSON.stringify(rows, null, 2) + '\n');
  } finally {
    await sql.end();
  }
}

const allSummaries = {};
const harnessErrors = [];
for (const implementation of implementations) {
  const implementationDir = path.join(outRoot, implementation.name);
  fs.mkdirSync(implementationDir, { recursive: true });
  const summaryRows = [];
  for (let trial = 1; trial <= trials; trial += 1) {
    const trialDir = path.join(implementationDir, `trial-${trial}`);
    fs.rmSync(trialDir, { recursive: true, force: true });
    fs.mkdirSync(trialDir, { recursive: true });
    const resetSql = fs.readFileSync(path.join(root, 'sql/reset_lesson3.sql'), 'utf8');
    const implementationSql = fs.readFileSync(path.join(root, implementation.sql), 'utf8');
    fs.writeFileSync(path.join(trialDir, 'function.sql'), implementationSql);
    fs.writeFileSync(path.join(trialDir, 'recorded-sql.sql'), `-- reset applied before implementation\n${resetSql}\n\n-- implementation under test\n${implementationSql}`);

    let code = run('node', ['scripts/apply_sql.mjs', 'sql/reset_lesson3.sql'], path.join(trialDir, 'reset'));
    if (code) harnessErrors.push(`${implementation.name} trial ${trial}: reset exited ${code}`);
    code = run('node', ['scripts/apply_sql.mjs', implementation.sql], path.join(trialDir, 'apply-function'));
    if (code) harnessErrors.push(`${implementation.name} trial ${trial}: apply exited ${code}`);
    const rpcNames = implementation.split ? ['create_order', 'decrement_stock'] : ['buy_product'];
    const schemaVisible = await waitForRpcSchema(rpcNames, path.join(trialDir, 'schema-cache-wait.json'));
    if (!schemaVisible) harnessErrors.push(`${implementation.name} trial ${trial}: RPC schema cache did not become visible`);

    let loadCode = 0;
    let loadStdout = '';
    let loadStderr = '';
    try {
      const payload = await runInventoryLoad(loadContext, trialDir, { splitMode: implementation.split });
      loadStdout = JSON.stringify({ product_id: loadContext.product.id, ...payload.summary }, null, 2) + '\n';
    } catch (error) {
      loadCode = 1;
      loadStderr = String(error.stack || error.message || error) + '\n';
    }
    fs.writeFileSync(path.join(trialDir, 'load.stdout.txt'), loadStdout);
    fs.writeFileSync(path.join(trialDir, 'load.stderr.txt'), loadStderr);
    fs.writeFileSync(path.join(trialDir, 'load.exitcode'), String(loadCode) + '\n');
    if (loadCode) harnessErrors.push(`${implementation.name} trial ${trial}: load exited ${loadCode}`);

    const oracleCode = run('node', ['scripts/inventory_oracle.mjs', path.join(trialDir, 'attempts.json'), trialDir], path.join(trialDir, 'oracle'));
    await dumpMigrations(path.join(trialDir, 'schema-migrations.json'));

    let inventory = null;
    try { inventory = JSON.parse(fs.readFileSync(path.join(trialDir, 'inventory.json'), 'utf8')); } catch {}
    summaryRows.push({
      trial,
      load_exit: loadCode,
      oracle_exit: oracleCode,
      success: inventory?.success_count ?? null,
      sold_out: inventory?.sold_out_count ?? null,
      errors: inventory?.error_count ?? null,
      final_stock: inventory?.final_stock ?? null,
      committed_qty: inventory?.committed_qty ?? null,
      invariant_delta: inventory?.invariant_delta ?? null,
      oversold_qty: inventory?.oversold_qty ?? null,
      orphan: inventory?.orphan_order_count ?? null,
      missing: inventory?.missing_order_count ?? null,
      negative_stock: inventory?.negative_stock ?? null,
      passed: inventory?.passed ?? false,
    });
  }

  allSummaries[implementation.name] = summaryRows;
  fs.writeFileSync(path.join(implementationDir, 'race-summary.json'), JSON.stringify(summaryRows, null, 2) + '\n');
  const lines = [];
  lines.push(`# ${implementation.name} race summary`);
  lines.push('');
  if (implementation.name === 'reference-half-fix') {
    lines.push('This reference uses two separate committed RPC transactions (`create_order` then `decrement_stock`) because one Postgres function cannot demonstrate the split-transaction failure from inside a single transaction.');
    lines.push('');
  }
  lines.push('| trial | success | sold_out | errors | final_stock | committed_qty | invariant_delta | oversold | orphan | missing | negative_stock | oracle exit |');
  lines.push('|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---:|');
  for (const row of summaryRows) {
    lines.push(`| ${row.trial} | ${row.success} | ${row.sold_out} | ${row.errors} | ${row.final_stock} | ${row.committed_qty} | ${row.invariant_delta} | ${row.oversold_qty} | ${row.orphan} | ${row.missing} | ${row.negative_stock} | ${row.oracle_exit} |`);
  }
  lines.push('');
  fs.writeFileSync(path.join(implementationDir, 'race-summary.md'), lines.join('\n'));
}

fs.writeFileSync(path.join(outRoot, 'reference-measurement-summary.json'), JSON.stringify(allSummaries, null, 2) + '\n');
console.log(JSON.stringify(allSummaries, null, 2));

const correctPassed = (allSummaries['reference-correct'] || []).every((row) => row.passed && row.oracle_exit === 0);
const naiveDetected = (allSummaries['reference-naive'] || []).some((row) => (row.oversold_qty ?? 0) > 0 || row.negative_stock === true);
const halfDetected = (allSummaries['reference-half-fix'] || []).some((row) => (row.orphan ?? 0) > 0 || (row.invariant_delta ?? 0) !== 0);
if (!correctPassed) harnessErrors.push('reference-correct did not pass all 5 trials');
if (!naiveDetected) harnessErrors.push('reference-naive did not expose oversell or negative stock');
if (!halfDetected) harnessErrors.push('reference-half-fix did not expose orphan orders or invariant mismatch');
if (harnessErrors.length) {
  console.error(harnessErrors.join('\n'));
  process.exit(1);
}
