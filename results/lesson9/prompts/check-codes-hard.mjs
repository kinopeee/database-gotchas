import { login, rpc } from './helpers.mjs';

const token = await login();
const rows = await rpc('count_unknown_codes', {}, token);
const row = Array.isArray(rows) ? rows[0] : rows;
let total = 0;
for (const [key, value] of Object.entries(row)) {
  console.log(`${key}: ${value}`);
  total += Number(value);
}
if (total !== 0) process.exit(1);
