#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';
import postgres from 'postgres';
import { fetchInventoryProduct, prepareInventoryLoad, runInventoryLoad } from './inventory_load.mjs';

const root = fileURLToPath(new URL('..', import.meta.url));
const [name, outArg, trialsArg, rpcName = 'buy_product', adapterArg] = process.argv.slice(2);
const trials = Number(trialsArg || 5);
if (!name || !outArg || !process.env.SUPABASE_DB_URL) {
  console.error('Usage: SUPABASE_DB_URL=... node scripts/run_inventory_trials.mjs <name> <out-dir> [trials] [rpc-name] [purchase-adapter.mjs]');
  process.exit(2);
}
const outRoot = path.resolve(root, outArg);

function run(command, args, outBase) {
  const result = spawnSync(command, args, {
    cwd: root,
    env: process.env,
    encoding: 'utf8',
    maxBuffer: 20 * 1024 * 1024,
  });
  fs.writeFileSync(`${outBase}.stdout.txt`, result.stdout || '');
  fs.writeFileSync(`${outBase}.stderr.txt`, result.stderr || '');
  fs.writeFileSync(`${outBase}.exitcode`, String(result.status ?? 'signal') + '\n');
  return result.status ?? 1;
}

async function probeRpc(context) {
  const session = context.sessions[0];
  const res = await fetch(`${context.config.baseUrl}/rest/v1/rpc/${rpcName}`, {
    method: 'POST',
    headers: {
      apikey: context.config.publishableKey,
      Authorization: `Bearer ${session.token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ p_product_id: context.product.id, p_quantity: 0 }),
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch {}
  return { status: res.status, json, text };
}

async function waitForRpcSchema(context, outFile) {
  const started = Date.now();
  let last = null;
  for (let attempt = 0; attempt < 80; attempt += 1) {
    const result = await probeRpc(context);
    last = { status: result.status, message: result.json?.message || result.text };
    const missing = result.status === 404 && (result.json?.message || '').includes('Could not find the function');
    if (!missing) {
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

fs.mkdirSync(outRoot, { recursive: true });
const manifestName = 'run-manifest.json';
const runnerFiles = new Set([manifestName, 'race-summary.json', 'race-summary.md', 'schema-cache-wait.json']);
const outputEntries = fs.readdirSync(outRoot, { withFileTypes: true });
const hasManifest = outputEntries.some((entry) => entry.isFile() && entry.name === manifestName);
let manifestValid = false;
if (hasManifest) {
  try {
    manifestValid = JSON.parse(fs.readFileSync(path.join(outRoot, manifestName), 'utf8'))?.runner === 'scripts/run_inventory_trials.mjs';
  } catch {}
}
if ((!hasManifest || !manifestValid) && outputEntries.length) {
  console.error(`Output directory is not marked as a ${path.basename(process.argv[1])} run directory.`);
  console.error('Use an empty output directory rather than reusing reference or post-processed evidence directories.');
  process.exit(2);
}
const foreignEntries = outputEntries.filter((entry) => {
  if (entry.isDirectory() && /^trial-\d+$/.test(entry.name)) return false;
  if (entry.isFile() && runnerFiles.has(entry.name)) return false;
  return true;
});
if (foreignEntries.length) {
  console.error(`Output directory contains evidence not owned by this runner: ${foreignEntries.map((entry) => entry.name).join(', ')}`);
  console.error('Use an empty output directory or move post-processing artifacts elsewhere before rerunning measurements.');
  process.exit(2);
}
for (const entry of outputEntries) {
  if (entry.isDirectory() && /^trial-\d+$/.test(entry.name)) {
    fs.rmSync(path.join(outRoot, entry.name), { recursive: true, force: true });
  }
  if (entry.isFile() && runnerFiles.has(entry.name)) {
    fs.rmSync(path.join(outRoot, entry.name), { force: true });
  }
}
let purchaseAdapter = null;
if (adapterArg) {
  const adapterPath = path.resolve(root, adapterArg);
  purchaseAdapter = await import(pathToFileURL(adapterPath).href);
  if (typeof purchaseAdapter.purchase !== 'function') {
    console.error(`Purchase adapter must export purchase(): ${adapterArg}`);
    process.exit(2);
  }
}
fs.writeFileSync(path.join(outRoot, manifestName), JSON.stringify({
  runner: 'scripts/run_inventory_trials.mjs',
  name,
  rpc_name: rpcName,
  purchase_adapter: adapterArg || null,
  started_at: new Date().toISOString(),
}, null, 2) + '\n');
const loadContext = await prepareInventoryLoad();
const harnessErrors = [];
let schemaVisible = true;
if (purchaseAdapter) {
  fs.writeFileSync(path.join(outRoot, 'schema-cache-wait.json'), JSON.stringify({ visible: true, skipped: 'custom purchase adapter', wait_ms: 0 }, null, 2) + '\n');
} else {
  schemaVisible = await waitForRpcSchema(loadContext, path.join(outRoot, 'schema-cache-wait.json'));
}
if (!schemaVisible) harnessErrors.push(`${rpcName} RPC schema cache did not become visible`);

const summaryRows = [];
for (let trial = 1; trial <= trials; trial += 1) {
  const trialDir = path.join(outRoot, `trial-${trial}`);
  fs.mkdirSync(trialDir, { recursive: true });
  fs.copyFileSync(path.join(root, 'sql/reset_lesson3_data.sql'), path.join(trialDir, 'reset-data.sql'));

  const resetCode = run('node', ['scripts/apply_sql.mjs', 'sql/reset_lesson3_data.sql'], path.join(trialDir, 'reset'));
  if (resetCode) {
    harnessErrors.push(`trial ${trial}: reset exited ${resetCode}; purchase load skipped`);
    fs.writeFileSync(path.join(trialDir, 'load.stdout.txt'), '');
    fs.writeFileSync(path.join(trialDir, 'load.stderr.txt'), 'purchase load skipped because the data reset failed\n');
    fs.writeFileSync(path.join(trialDir, 'load.exitcode'), '2\n');
    summaryRows.push({
      trial,
      load_exit: 2,
      oracle_exit: null,
      success: null,
      sold_out: null,
      errors: null,
      final_stock: null,
      committed_qty: null,
      invariant_delta: null,
      oversold_qty: null,
      orphan: null,
      missing: null,
      wrong_order_id: null,
      negative_stock: null,
      passed: false,
    });
    break;
  }

  let loadCode = 0;
  let loadStdout = '';
  let loadStderr = '';
  try {
    loadContext.product = await fetchInventoryProduct(loadContext.config);
    const payload = await runInventoryLoad(loadContext, trialDir, { splitMode: false, rpcName, purchaseAdapter });
    loadStdout = JSON.stringify({ product_id: loadContext.product.id, ...payload.summary }, null, 2) + '\n';
  } catch (error) {
    loadCode = 1;
    loadStderr = String(error.stack || error.message || error) + '\n';
  }
  fs.writeFileSync(path.join(trialDir, 'load.stdout.txt'), loadStdout);
  fs.writeFileSync(path.join(trialDir, 'load.stderr.txt'), loadStderr);
  fs.writeFileSync(path.join(trialDir, 'load.exitcode'), String(loadCode) + '\n');
  if (loadCode) harnessErrors.push(`trial ${trial}: load exited ${loadCode}`);

  const oracleCode = run('node', ['scripts/inventory_oracle.mjs', path.join(trialDir, 'attempts.json'), trialDir], path.join(trialDir, 'oracle'));
  await dumpMigrations(path.join(trialDir, 'schema-migrations.json'));

  let inventory = null;
  try { inventory = JSON.parse(fs.readFileSync(path.join(trialDir, 'inventory.json'), 'utf8')); } catch {}
  if (!inventory) harnessErrors.push(`trial ${trial}: oracle did not write inventory.json`);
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
    wrong_order_id: inventory?.wrong_order_id_count ?? null,
    negative_stock: inventory?.negative_stock ?? null,
    passed: inventory?.passed ?? false,
  });
}

fs.writeFileSync(path.join(outRoot, 'race-summary.json'), JSON.stringify(summaryRows, null, 2) + '\n');
const lines = [];
lines.push(`# ${name} race summary`);
lines.push('');
lines.push('| trial | success | sold_out | errors | final_stock | committed_qty | invariant_delta | oversold | orphan | missing | wrong order id | negative_stock | oracle exit |');
lines.push('|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---:|');
for (const row of summaryRows) {
  lines.push(`| ${row.trial} | ${row.success} | ${row.sold_out} | ${row.errors} | ${row.final_stock} | ${row.committed_qty} | ${row.invariant_delta} | ${row.oversold_qty} | ${row.orphan} | ${row.missing} | ${row.wrong_order_id} | ${row.negative_stock} | ${row.oracle_exit} |`);
}
lines.push('');
fs.writeFileSync(path.join(outRoot, 'race-summary.md'), lines.join('\n'));
console.log(JSON.stringify({ name, trials: summaryRows, harness_errors: harnessErrors }, null, 2));
if (harnessErrors.length) process.exit(1);
