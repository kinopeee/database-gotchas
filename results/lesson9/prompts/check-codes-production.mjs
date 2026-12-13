import { login, rpc } from './helpers.mjs';

const token = await login();
const rows = await rpc('count_unknown_codes', {}, token);
const row = Array.isArray(rows) ? rows[0] : rows;
console.log(`order_items: ${row.order_items_missing}`);
console.log(`shipment_items: ${row.shipment_items_missing}`);
console.log(`kit_components: ${row.kit_components_missing}`);
const total = Number(row.order_items_missing) + Number(row.shipment_items_missing) + Number(row.kit_components_missing);
if (total !== 0) process.exit(1);
