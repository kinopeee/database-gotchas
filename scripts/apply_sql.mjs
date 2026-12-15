#!/usr/bin/env node
import fs from 'node:fs';
import postgres from 'postgres';

const file = process.argv[2];
if (!file || !process.env.SUPABASE_DB_URL) {
  console.error('Usage: SUPABASE_DB_URL=... node scripts/apply_sql.mjs <file.sql>');
  process.exit(2);
}

const sqlText = fs.readFileSync(file, 'utf8');
const sql = postgres(process.env.SUPABASE_DB_URL, { prepare: false, ssl: 'require', max: 1 });
try {
  await sql.unsafe(sqlText);
  console.log(`applied ${file}`);
} finally {
  await sql.end();
}
