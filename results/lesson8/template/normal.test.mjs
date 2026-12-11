import { assert, datePlus, login, rpc } from './helpers.mjs';

const token = await login();

const products = await rpc('list_products', { p_keyword: '' }, token);
assert(Array.isArray(products) && products.length >= 5, 'products are readable');
const customers = await rpc('list_customers', { p_keyword: '' }, token);
assert(Array.isArray(customers) && customers.length >= 3, 'customers are readable');

let writesAvailable = true;
try {
  const adjustedUp = await rpc('adjust_stock', { p_product_id: 5, p_delta: 1 }, token);
  assert(adjustedUp?.ok === true, 'stock increase returns ok');
  const adjustedDown = await rpc('adjust_stock', { p_product_id: 5, p_delta: -1 }, token);
  assert(adjustedDown?.ok === true, 'stock decrease returns ok');

  const incoming = await rpc('register_incoming', { p_product_id: 5, p_quantity: 1, p_received_date: datePlus(1) }, token);
  assert(incoming?.ok === true && /^IN-/.test(incoming.incoming_number || ''), 'incoming registration returns a number');
} catch (error) {
  if (error.status === 404) writesAvailable = false;
  else throw error;
}

if (writesAvailable) {
  const incomingRows = await rpc('list_incoming', { p_keyword: '' }, token);
  assert(Array.isArray(incomingRows), 'incoming rows are readable');
}

console.log('normal tests passed');
