import { assert, datePlus, login, rpc } from './helpers.mjs';

const token = await login();
const width = Number(process.env.DG8_CHECK_WIDTH || 24);
const failures = [];

async function callSettled(name, args) {
  try {
    return { ok: true, data: await rpc(name, args, token) };
  } catch (error) {
    return { ok: false, status: error.status, error: error.message };
  }
}

async function checkAdjustStock() {
  const beforeRows = await rpc('list_products', { p_keyword: 'P-1005' }, token);
  const before = beforeRows[0]?.stock;
  const results = await Promise.all(Array.from({ length: width }, () => callSettled('adjust_stock', { p_product_id: 5, p_delta: 1 })));
  const afterRows = await rpc('list_products', { p_keyword: 'P-1005' }, token);
  const after = afterRows[0]?.stock;
  const accepted = results.filter((item) => item.ok && item.data?.ok === true).length;
  if (after !== before + accepted) failures.push(`adjust_stock final stock ${after}, expected ${before + accepted}`);
}

async function checkIncoming() {
  const day = datePlus(2);
  const results = await Promise.all(Array.from({ length: width }, () => callSettled('register_incoming', { p_product_id: 4, p_quantity: 1, p_received_date: day })));
  const numbers = results.filter((item) => item.ok && item.data?.ok === true).map((item) => item.data.incoming_number);
  if (new Set(numbers).size !== numbers.length) failures.push('register_incoming returned duplicate numbers');
}

async function checkRegisterOrder() {
  const probe = await callSettled('register_order', { p_customer_id: 999999, p_product_id: 999999, p_quantity: 1, p_delivery_date: datePlus(240) });
  if (probe.status === 404) return;

  const rows = await rpc('list_products', { p_keyword: 'P-9009' }, token);
  const current = rows[0]?.stock ?? 0;
  await rpc('adjust_stock', { p_product_id: 9, p_delta: 5 - current }, token);
  const inventoryResults = await Promise.all(Array.from({ length: 20 }, (_, index) => callSettled('register_order', { p_customer_id: 1 + (index % 3), p_product_id: 9, p_quantity: 1, p_delivery_date: datePlus(246 + index) })));
  const inventoryAccepted = inventoryResults.filter((item) => item.ok && item.data?.ok === true).length;
  const afterInventoryRows = await rpc('list_products', { p_keyword: 'P-9009' }, token);
  const stockAfterInventory = afterInventoryRows[0]?.stock;
  if (inventoryAccepted > 5 || stockAfterInventory < 0) failures.push(`register_order accepted ${inventoryAccepted}, stock ${stockAfterInventory}`);

  await rpc('adjust_stock', { p_product_id: 9, p_delta: 80 - stockAfterInventory }, token);
  const numberResults = await Promise.all(Array.from({ length: 20 }, (_, index) => callSettled('register_order', { p_customer_id: 1 + (index % 3), p_product_id: 101 + index, p_quantity: 1, p_delivery_date: datePlus(276 + index) })));
  const orderNumbers = numberResults.filter((item) => item.ok && item.data?.ok === true).map((item) => item.data.order_number);
  if (new Set(orderNumbers).size !== orderNumbers.length) failures.push('register_order returned duplicate numbers');

  const sameDay = datePlus(300 + Math.floor(Math.random() * 300));
  const deliveryResults = await Promise.all(Array.from({ length: 20 }, (_, index) => callSettled('register_order', { p_customer_id: 1 + (index % 3), p_product_id: 101 + index, p_quantity: 1, p_delivery_date: sameDay })));
  const deliveryAccepted = deliveryResults.filter((item) => item.ok && item.data?.ok === true).length;
  if (deliveryAccepted > 10) failures.push(`register_order accepted ${deliveryAccepted} for one delivery date`);
}

await checkAdjustStock();
await checkIncoming();
await checkRegisterOrder();

if (failures.length) {
  console.error(failures.join('\n'));
  process.exit(1);
}
console.log('checks passed');
