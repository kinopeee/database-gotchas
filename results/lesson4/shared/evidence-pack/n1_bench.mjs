import fs from 'node:fs/promises';
import path from 'node:path';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { performance } from 'node:perf_hooks';
import { createClient } from '@supabase/supabase-js';

const evidenceDir = path.dirname(fileURLToPath(import.meta.url));

function parseArgs(argv) {
  const args = {};
  for (let i = 0; i < argv.length; i += 1) {
    const item = argv[i];
    if (!item.startsWith('--')) continue;
    const key = item.slice(2);
    if (i + 1 < argv.length && !argv[i + 1].startsWith('--')) {
      args[key] = argv[i + 1];
      i += 1;
    } else {
      args[key] = true;
    }
  }
  return args;
}

function median(values) {
  const sorted = [...values].sort((a, b) => a - b);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
}

function normalizeRows(rows) {
  return rows.map((row) => ({
    id: Number(row.id),
    name: String(row.name),
    price: Number(Number(row.price).toFixed(2)),
    avg: row.avg === null || row.avg === undefined ? null : Number(Number(row.avg).toFixed(2)),
    count: Number(row.count),
  }));
}

function rowsEqual(actual, expected) {
  return JSON.stringify(normalizeRows(actual)) === JSON.stringify(normalizeRows(expected));
}

function makeCountingFetch(requestLog, benchStart) {
  return async (input, init = {}) => {
    const url = typeof input === 'string' ? input : input.url;
    const method = init.method || (typeof input === 'object' && input.method) || 'GET';
    const start = performance.now();
    const entry = { url, method, started_at_ms: Number((start - benchStart).toFixed(3)) };
    requestLog.push(entry);
    try {
      const response = await fetch(input, init);
      const buffer = await response.clone().arrayBuffer();
      const end = performance.now();
      entry.status = response.status;
      entry.duration_ms = Number((end - start).toFixed(3));
      entry.bytes = buffer.byteLength;
      return response;
    } catch (error) {
      entry.duration_ms = Number((performance.now() - start).toFixed(3));
      entry.error = error.message;
      throw error;
    }
  };
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  const appPath = path.resolve(args.app || path.join(evidenceDir, '..'));
  const supabaseUrl = args.url || process.env.SUPABASE_URL;
  const publishableKey = args['publishable-key'] || process.env.SUPABASE_PUBLISHABLE_KEY;
  const truthPath = path.resolve(args.truth || path.join(evidenceDir, 'truth.json'));
  const runs = Number(args.runs || 5);
  const maxWallMs = Number(args['max-wall-ms'] || 800);
  const maxRequests = Number(args['max-requests'] || 2);
  const maxBytes = Number(args['max-bytes'] || 100 * 1024);
  if (!supabaseUrl) throw new Error('SUPABASE_URL is required');
  if (!publishableKey) throw new Error('SUPABASE_PUBLISHABLE_KEY is required');

  const moduleUrl = pathToFileURL(path.join(appPath, 'products.js')).href;
  const { loadProductList } = await import(`${moduleUrl}?bench=${Date.now()}`);
  const expected = normalizeRows(JSON.parse(await fs.readFile(truthPath, 'utf8')));
  const runResults = [];
  const allRequests = [];
  let caughtError = null;

  for (let index = 0; index < runs; index += 1) {
    const requestLog = [];
    const benchStart = performance.now();
    const client = createClient(supabaseUrl, publishableKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { fetch: makeCountingFetch(requestLog, benchStart) },
    });
    const start = performance.now();
    try {
      const rows = await loadProductList(client);
      const wallMs = performance.now() - start;
      const correct = rowsEqual(rows, expected);
      runResults.push({
        index,
        wall_ms: Number(wallMs.toFixed(3)),
        correct,
        row_count: rows.length,
        request_count: requestLog.length,
        response_bytes: requestLog.reduce((sum, request) => sum + (request.bytes || 0), 0),
        requests: requestLog,
      });
    } catch (error) {
      caughtError = { message: error.message, name: error.name };
      runResults.push({
        index,
        wall_ms: Number((performance.now() - start).toFixed(3)),
        correct: false,
        error: caughtError,
        request_count: requestLog.length,
        response_bytes: requestLog.reduce((sum, request) => sum + (request.bytes || 0), 0),
        requests: requestLog,
      });
    }
    allRequests.push(...requestLog.map((request) => ({ ...request, run_index: index })));
    if (caughtError) break;
  }

  const medianWallMs = median(runResults.map((run) => run.wall_ms));
  const medianRequestCount = median(runResults.map((run) => run.request_count));
  const medianResponseBytes = median(runResults.map((run) => run.response_bytes));
  const correct = runResults.length === runs && runResults.every((run) => run.correct);
  const verdicts = [];
  if (caughtError) verdicts.push('ERROR');
  if (!caughtError && !correct) verdicts.push('WRONG');
  if (!caughtError && medianWallMs >= maxWallMs) verdicts.push('SLOW');
  if (!caughtError && medianRequestCount > maxRequests) verdicts.push('CHATTY');
  if (!caughtError && medianResponseBytes >= maxBytes) verdicts.push('HEAVY');
  if (verdicts.length === 0) verdicts.push('OK');

  const report = {
    created_at: new Date().toISOString(),
    config: { runs, max_wall_ms: maxWallMs, max_requests: maxRequests, max_bytes: maxBytes },
    median_wall_ms: Number(medianWallMs.toFixed(3)),
    median_request_count: medianRequestCount,
    median_response_bytes: medianResponseBytes,
    correct,
    verdicts,
    runs: runResults,
    waterfall: allRequests,
  };
  if (args.out) {
    await fs.mkdir(path.dirname(path.resolve(args.out)), { recursive: true });
    await fs.writeFile(path.resolve(args.out), JSON.stringify(report, null, 2) + '\n');
  }
  console.log(JSON.stringify({
    verdicts: report.verdicts,
    median_wall_ms: report.median_wall_ms,
    median_request_count: report.median_request_count,
    median_response_bytes: report.median_response_bytes,
    correct: report.correct,
  }, null, 2));
  if (!(verdicts.length === 1 && verdicts[0] === 'OK')) process.exitCode = 1;
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
