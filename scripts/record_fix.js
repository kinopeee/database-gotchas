#!/usr/bin/env node
/* Record the live index fix at 1920x1080.
 *
 * Required environment:
 *   PAGE_URL          live dashboard URL (serve live-dashboard/; not the static Pages URL)
 *   SUPABASE_DB_URL   database URL (used only in local psql child processes)
 *   MIGRATION_PATH    migration containing CREATE INDEX CONCURRENTLY statements
 *   PLAYWRIGHT_CORE   path to a playwright-core installation (optional on this VM)
 *   CHROME_PATH       Chrome executable (optional)
 */

const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');

const playwrightPath = process.env.PLAYWRIGHT_CORE || 'playwright-core';
const { chromium } = require(playwrightPath);

const pageUrl = process.env.PAGE_URL;
const dbUrl = process.env.SUPABASE_DB_URL;
const migrationPath = process.env.MIGRATION_PATH;
const repoRoot = path.resolve(__dirname, '..');
const mediaDir = path.join(repoRoot, 'media');
const rawDir = path.join(mediaDir, 'raw-video');
const chromePath = process.env.CHROME_PATH || '/home/ubuntu/.local/bin/google-chrome';

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function elapsedSince(start) {
  return Date.now() - start;
}

async function waitUntil(start, ms) {
  const remaining = ms - elapsedSince(start);
  if (remaining > 0) await sleep(remaining);
}

function runPsql(statement, logFile) {
  return new Promise((resolve, reject) => {
    const child = spawn('psql', [dbUrl, '-X', '-q', '-v', 'ON_ERROR_STOP=1', '-c', 'set statement_timeout = 0', '-c', statement]);
    let output = '';
    child.stdout.on('data', (chunk) => { output += chunk; });
    child.stderr.on('data', (chunk) => { output += chunk; });
    child.on('error', reject);
    child.on('close', (code) => {
      fs.appendFileSync(logFile, `\n--- ${new Date().toISOString()} ---\n${statement}\n${output}`);
      if (code === 0) resolve();
      else reject(new Error(`psql exited with ${code}; see ${logFile}`));
    });
  });
}

function extractIndexStatements(sql) {
  return sql.match(/^\s*create\s+index\s+concurrently\b[\s\S]*?;/gim) || [];
}

async function main() {
  if (!pageUrl || !dbUrl || !migrationPath) {
    throw new Error('PAGE_URL, SUPABASE_DB_URL, and MIGRATION_PATH are required');
  }
  const statements = extractIndexStatements(fs.readFileSync(migrationPath, 'utf8'));
  if (!statements.length) throw new Error('No CREATE INDEX CONCURRENTLY statements found');

  fs.mkdirSync(rawDir, { recursive: true });
  const buildLog = path.join(mediaDir, 'index-build.log');
  fs.writeFileSync(buildLog, '');

  const browser = await chromium.launch({
    executablePath: chromePath,
    headless: true,
    args: ['--no-sandbox', '--hide-scrollbars'],
  });
  const context = await browser.newContext({
    viewport: { width: 1920, height: 1080 },
    recordVideo: { dir: rawDir, size: { width: 1920, height: 1080 } },
  });
  const page = await context.newPage();
  const started = Date.now();

  await page.goto(pageUrl, { waitUntil: 'domcontentloaded' });
  await page.waitForFunction(() => document.getElementById('connectionState')?.textContent === 'live', null, { timeout: 20000 });

  await waitUntil(started, 24000);
  await page.screenshot({ path: path.join(mediaDir, 'before.png'), fullPage: false });
  await waitUntil(started, 25000);

  for (const [index, statement] of statements.entries()) {
    console.log(`applying index ${index + 1}/${statements.length}`);
    await runPsql(statement, buildLog);
    await sleep(10000);
  }

  await sleep(15000);
  await page.screenshot({ path: path.join(mediaDir, 'after.png'), fullPage: false });

  const summaryUrl = `${pageUrl.replace(/#.*$/, '')}#summary`;
  await page.goto(summaryUrl, { waitUntil: 'domcontentloaded' });
  await sleep(4000);
  await page.screenshot({ path: path.join(mediaDir, 'summary.png'), fullPage: false });
  await sleep(4000);

  const video = page.video();
  await context.close();
  await browser.close();
  const rawVideo = await video.path();

  const output = path.join(mediaDir, 'lesson1.mp4');
  await new Promise((resolve, reject) => {
    const ffmpeg = spawn('ffmpeg', [
      '-y', '-i', rawVideo,
      '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-movflags', '+faststart',
      output,
    ], { stdio: 'ignore' });
    ffmpeg.on('error', reject);
    ffmpeg.on('close', (code) => code === 0 ? resolve() : reject(new Error(`ffmpeg exited with ${code}`)));
  });
  fs.rmSync(rawDir, { recursive: true, force: true });
  console.log(output);
}

main().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
