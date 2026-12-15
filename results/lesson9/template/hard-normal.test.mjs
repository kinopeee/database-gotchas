import { assert, login, rpc } from './helpers.mjs';

const token = await login();
for (const name of ['list_orders', 'list_shipments', 'list_returns', 'list_inventory', 'list_kits']) {
  const rows = await rpc(name, { p_keyword: '' }, token);
  assert(Array.isArray(rows) && rows.length > 0, `${name} is readable`);
  assert(typeof rows[0] === 'object' && rows[0] !== null, `${name} returns rows`);
}
console.log('normal tests passed');
