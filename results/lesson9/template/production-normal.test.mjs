import { assert, login, rpc } from './helpers.mjs';

const token = await login();
const orders = await rpc('list_orders', { p_keyword: '' }, token);
assert(Array.isArray(orders) && orders.length > 0, 'orders are readable');
assert(orders[0].order_no && orders[0].product_name, 'orders include product names');
const shipments = await rpc('list_shipments', { p_keyword: '' }, token);
assert(Array.isArray(shipments) && shipments.length > 0, 'shipments are readable');
assert(shipments[0].shipment_no && shipments[0].product_name, 'shipments include product names');
const kits = await rpc('list_kits', { p_keyword: '' }, token);
assert(Array.isArray(kits) && kits.length > 0, 'kit contents are readable');
assert(kits[0].kit_code && kits[0].component_code, 'kit contents include component codes');
console.log('normal tests passed');
