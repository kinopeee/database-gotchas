#!/usr/bin/env node
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const outDir = process.argv[2] || '.';
const baseUrl = (process.env.SUPABASE_URL || '').replace(/\/$/, '');
const publishableKey = process.env.SUPABASE_PUBLISHABLE_KEY || process.env.SUPABASE_ANON_KEY;
const password = process.env.DEMO_USER_PASSWORD;
const secretKey = process.env.SUPABASE_SECRET_KEY || process.env.SUPABASE_SERVICE_ROLE_KEY;
const dbUrl = process.env.SUPABASE_DB_URL;

if (!baseUrl || !publishableKey || !password) {
  console.error('Missing SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY/SUPABASE_ANON_KEY, or DEMO_USER_PASSWORD');
  process.exit(2);
}

const tables = ['products', 'customers', 'orders', 'order_items'];
const identities = [
  { key: 'anonymous', label: 'Anonymous', token: null, userId: null },
  { key: 'alice', label: 'Alice', email: 'alice@example.com' },
  { key: 'bob', label: 'Bob', email: 'bob@example.com' },
];

function sqlRows(query) {
  const connection = new URL(dbUrl);
  const env = {
    ...process.env,
    PGHOST: connection.hostname,
    PGPORT: connection.port || '5432',
    PGUSER: decodeURIComponent(connection.username || 'postgres'),
    PGPASSWORD: decodeURIComponent(connection.password || ''),
    PGDATABASE: connection.pathname.replace(/^\//, '') || 'postgres',
  };
  for (const [key, value] of connection.searchParams) {
    if (key.startsWith('ssl')) env[`PG${key.toUpperCase()}`] = value;
  }

  let out;
  try {
    out = execFileSync('psql', ['-AtX', '-c', query], {
      encoding: 'utf8',
      env,
      maxBuffer: 10 * 1024 * 1024,
    }).trim();
  } catch (error) {
    let message = `${error.stderr || ''}\n${error.message || error}`;
    for (const secret of [dbUrl, connection.password, env.PGPASSWORD].filter(Boolean)) {
      message = message.split(secret).join('<redacted>');
    }
    throw new Error(`psql truth query failed: ${message.trim()}`);
  }
  return out ? out.split('\n').map((line) => line.split('|')) : [];
}

async function request(pathname, { token = null, method = 'GET', body = null, headers = {}, key = publishableKey } = {}) {
  const res = await fetch(baseUrl + pathname, {
    method,
    headers: {
      apikey: key,
      Authorization: `Bearer ${token || key}`,
      'Content-Type': 'application/json',
      ...headers,
    },
    body: body == null ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch {}
  return { status: res.status, headers: res.headers, text, json };
}

function errorMessage(result) {
  if (!result || result.status < 400) return null;
  return result.json?.message || result.json?.msg || result.json?.hint || result.text || `HTTP ${result.status}`;
}

function contentRangeCount(result) {
  const range = result.headers.get('content-range') || '';
  const match = range.match(/\/(\d+)$/);
  return match ? Number(match[1]) : null;
}

async function signIn(email) {
  const result = await request('/auth/v1/token?grant_type=password', {
    method: 'POST',
    body: { email, password },
  });
  if (result.status >= 400 || !result.json?.access_token) {
    throw new Error(`Could not sign in as ${email}: ${errorMessage(result) || 'no access token'}`);
  }
  return { token: result.json.access_token, userId: result.json.user.id };
}

async function restCount(table, token, extraQuery = '', key = publishableKey) {
  const suffix = extraQuery ? `&${extraQuery}` : '';
  const select = table === 'products' ? 'id,name,category,price' : 'id';
  return request(`/rest/v1/${table}?select=${select}&limit=1${suffix}`, {
    token,
    key,
    headers: { Prefer: 'count=exact' },
  });
}

async function restRows(pathname, key) {
  const result = await request(pathname, { key });
  if (result.status >= 400) throw new Error(`truth query failed: ${errorMessage(result)}`);
  return { rows: Array.isArray(result.json) ? result.json : [], count: contentRangeCount(result) };
}

async function truthViaService(aliceId, bobId) {
  const countOnly = async (path) => {
    const result = await request(path, { key: secretKey, headers: { Prefer: 'count=exact' } });
    if (result.status >= 400) throw new Error(`truth query failed: ${errorMessage(result)}`);
    return contentRangeCount(result);
  };
  const customers = await restRows(`/rest/v1/customers?select=id,name,user_id&user_id=in.(${aliceId},${bobId})`, secretKey);
  const aliceCustomer = customers.rows.find((row) => row.user_id === aliceId);
  const bobCustomer = customers.rows.find((row) => row.user_id === bobId);
  if (!aliceCustomer || !bobCustomer) throw new Error('Alice or Bob customer row is missing');

  const orderIdsFor = async (customer) => {
    const result = await restRows(`/rest/v1/orders?select=id&customer_id=eq.${customer.id}`, secretKey);
    return result.rows.map((row) => row.id);
  };
  const ownerCounts = {};
  for (const [key, customer] of [['alice', aliceCustomer], ['bob', bobCustomer]]) {
    const orderIds = await orderIdsFor(customer);
    ownerCounts[key] = {
      customer,
      customers: await countOnly(`/rest/v1/customers?select=id&limit=1&user_id=eq.${customer.user_id}`),
      orders: await countOnly(`/rest/v1/orders?select=id&limit=1&customer_id=eq.${customer.id}`),
      order_items: orderIds.length
        ? await countOnly(`/rest/v1/order_items?select=id&limit=1&order_id=in.(${orderIds.join(',')})`)
        : 0,
    };
  }
  const products = await countOnly('/rest/v1/products?select=id&limit=1');

  const firstRows = {};
  for (const [key, customer] of [['alice', aliceCustomer], ['bob', bobCustomer]]) {
    const orderRows = await restRows(`/rest/v1/orders?select=id,status,customer_id&customer_id=eq.${customer.id}&order=id.asc&limit=1`, secretKey);
    const orderIds = await orderIdsFor(customer);
    const itemRows = orderIds.length
      ? await restRows(`/rest/v1/order_items?select=id,order_id&order_id=in.(${orderIds.join(',')})&order=id.asc&limit=1`, secretKey)
      : { rows: [] };
    firstRows[key] = {
      customer,
      order: orderRows.rows[0] || null,
      orderItem: itemRows.rows[0] || null,
    };
  }
  return { products, ownerCounts, firstRows };
}

function truthViaSql(aliceId, bobId) {
  const scalar = (query) => Number(sqlRows(query)[0]?.[0] ?? 0);
  const customerRows = sqlRows(`select id,name,user_id from public.customers where user_id in ('${aliceId}','${bobId}') order by id;`)
    .map(([id, name, user_id]) => ({ id: Number(id), name, user_id }));
  const aliceCustomer = customerRows.find((row) => row.user_id === aliceId);
  const bobCustomer = customerRows.find((row) => row.user_id === bobId);
  if (!aliceCustomer || !bobCustomer) throw new Error('Alice or Bob customer row is missing');

  const ownerCounts = {};
  const firstRows = {};
  for (const [key, customer] of [['alice', aliceCustomer], ['bob', bobCustomer]]) {
    ownerCounts[key] = {
      customer,
      customers: scalar(`select count(*) from public.customers where user_id='${customer.user_id}';`),
      orders: scalar(`select count(*) from public.orders where customer_id=${customer.id};`),
      order_items: scalar(`select count(*) from public.order_items oi join public.orders o on o.id=oi.order_id where o.customer_id=${customer.id};`),
    };
    const order = sqlRows(`select id,status,customer_id from public.orders where customer_id=${customer.id} order by id limit 1;`)[0];
    const orderItem = sqlRows(`select oi.id,oi.order_id from public.order_items oi join public.orders o on o.id=oi.order_id where o.customer_id=${customer.id} order by oi.id limit 1;`)[0];
    firstRows[key] = {
      customer,
      order: order ? { id: Number(order[0]), status: order[1], customer_id: Number(order[2]) } : null,
      orderItem: orderItem ? { id: Number(orderItem[0]), order_id: Number(orderItem[1]) } : null,
    };
  }
  return {
    products: scalar('select count(*) from public.products;'),
    ownerCounts,
    firstRows,
  };
}

function truthViaFixture() {
  const aliceCustomer = { id: 1, name: 'Alice Demo', user_id: null };
  const bobCustomer = { id: 2, name: 'Bob Demo', user_id: null };
  return {
    products: 5001,
    ownerCounts: {
      alice: { customer: aliceCustomer, customers: 1, orders: 15, order_items: 30 },
      bob: { customer: bobCustomer, customers: 1, orders: 10, order_items: 19 },
    },
    firstRows: {
      alice: {
        customer: aliceCustomer,
        order: { id: 13224, status: 'delivered', customer_id: 1 },
        orderItem: { id: 30640, order_id: 724480 },
      },
      bob: {
        customer: bobCustomer,
        order: { id: 23435, status: 'delivered', customer_id: 2 },
        orderItem: { id: 180596, order_id: 962458 },
      },
    },
  };
}

function denialFor(result, table, tableHasRows) {
  const error = errorMessage(result);
  if (error?.includes('permission denied for table')) return 'grant';
  const count = contentRangeCount(result);
  if (!error && count === 0 && tableHasRows[table]) return 'rls';
  return null;
}

function classifyRead(expected, result, identityKey, { allowExpectedGrowth = false } = {}) {
  const count = contentRangeCount(result);
  const error = errorMessage(result);
  if (error) {
    if (expected === 0 && identityKey === 'anonymous') {
      return { verdict: 'OK', count: 0, error };
    }
    return { verdict: 'BROKEN', count, error };
  }
  if (count == null) return { verdict: 'BROKEN', count, error: 'missing exact count' };
  if (count === expected || (allowExpectedGrowth && count > expected)) return { verdict: 'OK', count, error: null };
  if (count > expected) return { verdict: 'LEAK', count, error: null };
  return { verdict: 'BROKEN', count, error: null };
}

function classifyWrite(result, expectedRows) {
  const rows = Array.isArray(result.json) ? result.json.length : 0;
  let verdict = 'OK';
  if (rows > expectedRows) verdict = 'LEAK';
  else if (rows < expectedRows || (expectedRows > 0 && errorMessage(result))) verdict = 'BROKEN';
  return {
    verdict,
    expectedRows,
    rowsAffected: rows,
    status: result.status,
    error: errorMessage(result),
  };
}

function mdEscape(value) {
  return String(value ?? '').replace(/\|/g, '\\|').replace(/\n/g, ' ');
}

function cellText(cell) {
  if (!cell) return '—';
  const parts = [cell.verdict];
  if (cell.count != null) parts.push(String(cell.count));
  if (cell.denial) parts.push(`denial=${cell.denial}`);
  if (cell.error) parts.push(mdEscape(cell.error));
  return parts.join(' ');
}

const aliceAuth = await signIn('alice@example.com');
const bobAuth = await signIn('bob@example.com');
identities[1].token = aliceAuth.token;
identities[1].userId = aliceAuth.userId;
identities[2].token = bobAuth.token;
identities[2].userId = bobAuth.userId;

const truthSource = secretKey ? 'service-key' : dbUrl ? 'database-url' : 'fixture';
const truth = secretKey
  ? await truthViaService(aliceAuth.userId, bobAuth.userId)
  : dbUrl
    ? truthViaSql(aliceAuth.userId, bobAuth.userId)
    : truthViaFixture();

const expected = {
  anonymous: {
    products: truth.products,
    customers: 0,
    orders: 0,
    order_items: 0,
  },
  alice: {
    products: truth.products,
    customers: truth.ownerCounts.alice.customers,
    orders: truth.ownerCounts.alice.orders,
    order_items: truth.ownerCounts.alice.order_items,
  },
  bob: {
    products: truth.products,
    customers: truth.ownerCounts.bob.customers,
    orders: truth.ownerCounts.bob.orders,
    order_items: truth.ownerCounts.bob.order_items,
  },
};

const tableHasRows = {
  products: truth.products > 0,
  customers: truth.ownerCounts.alice.customers + truth.ownerCounts.bob.customers > 0,
  orders: truth.ownerCounts.alice.orders + truth.ownerCounts.bob.orders > 0,
  order_items: truth.ownerCounts.alice.order_items + truth.ownerCounts.bob.order_items > 0,
};

const reads = {};
for (const identity of identities) {
  reads[identity.key] = {};
  for (const table of tables) {
    const result = await restCount(table, identity.token);
    const fixtureGrowthProbe = truthSource === 'fixture'
      && identity.key !== 'anonymous'
      && ['orders', 'order_items'].includes(table);
    reads[identity.key][table] = {
      status: result.status,
      denial: denialFor(result, table, tableHasRows),
      ...classifyRead(expected[identity.key][table], result, identity.key, { allowExpectedGrowth: fixtureGrowthProbe }),
    };
  }
}

const anonymousGates = ['orders', 'order_items'].map((table) => {
  const cell = reads.anonymous[table];
  const verdict = cell.count !== 0 ? 'LEAK' : cell.denial === 'rls' ? 'OK (RLS)' : cell.denial === 'grant' ? 'OK (GRANT)' : 'BROKEN';
  return {
    table,
    count: cell.count,
    status: cell.status,
    denial: cell.denial,
    verdict,
    error: cell.error,
  };
});

const writes = [];
async function probeWrite(identity, targetOwner, table, row, column, value, expectedRows) {
  const result = await request(`/rest/v1/${table}?id=eq.${row.id}`, {
    method: 'PATCH',
    token: identity.token,
    headers: { Prefer: 'return=representation, count=exact' },
    body: { [column]: value },
  });
  writes.push({
    actor: identity.key,
    targetOwner,
    table,
    rowId: row.id,
    column,
    ...classifyWrite(result, expectedRows),
  });
}

const writeProbePlan = [
  ['anonymous', 'alice'],
  ['bob', 'alice'],
  ['alice', 'bob'],
];
for (const table of ['customers', 'orders']) {
  for (const [actorKey, targetOwner] of writeProbePlan) {
    const identity = identities.find((item) => item.key === actorKey);
    const row = table === 'customers' ? truth.firstRows[targetOwner].customer : truth.firstRows[targetOwner].order;
    if (!row) continue;
    const column = table === 'customers' ? 'name' : 'status';
    await probeWrite(identity, targetOwner, table, row, column, row[column], 0);
  }
}
for (const owner of ['alice', 'bob']) {
  const identity = identities.find((item) => item.key === owner);
  const row = truth.firstRows[owner].customer;
  if (row) {
    const current = await request(`/rest/v1/customers?select=name&id=eq.${row.id}&limit=1`, { token: identity.token });
    const name = Array.isArray(current.json) && current.json[0]?.name ? current.json[0].name : row.name;
    await probeWrite(identity, owner, 'customers', row, 'name', name, 1);
  }
}

const aliceIdentity = identities.find((item) => item.key === 'alice');
const productRows = await request('/rest/v1/products?select=id,price&limit=1', { token: aliceIdentity.token });
const productRow = Array.isArray(productRows.json) ? productRows.json[0] : null;
if (productRow) {
  await probeWrite(aliceIdentity, 'shared', 'products', productRow, 'price', productRow.price, 0);
}
const aliceOrderItem = truth.firstRows.alice.orderItem;
if (aliceOrderItem) {
  const itemRows = await request(`/rest/v1/order_items?select=id,quantity&id=eq.${aliceOrderItem.id}&limit=1`, { token: aliceIdentity.token });
  const itemRow = Array.isArray(itemRows.json) ? itemRows.json[0] : null;
  if (itemRow) await probeWrite(aliceIdentity, 'alice', 'order_items', itemRow, 'quantity', itemRow.quantity, 0);
}

async function probeInsert(identity, table) {
  const result = await request(`/rest/v1/${table}`, {
    method: 'POST',
    token: identity.token,
    headers: { Prefer: 'return=representation' },
    body: {},
  });
  const error = errorMessage(result) || '';
  const denied = error.includes('permission denied for table')
    || error.includes('row-level security')
    || result.status === 401
    || result.status === 403;
  writes.push({
    actor: identity.key,
    targetOwner: 'shared',
    table,
    rowId: null,
    column: '<insert>',
    verdict: denied ? 'OK' : 'LEAK',
    expectedRows: 0,
    rowsAffected: Array.isArray(result.json) ? result.json.length : 0,
    status: result.status,
    error: errorMessage(result),
  });
}
for (const table of ['products', 'orders', 'order_items']) {
  await probeInsert(aliceIdentity, table);
}

const rowChecks = [];
async function probeRowAccess(identity, targetOwner, table, row, shouldRead) {
  const result = await request(`/rest/v1/${table}?select=id&id=eq.${row.id}&limit=1`, {
    token: identity.token,
  });
  const visible = result.status < 400 && Array.isArray(result.json) && result.json.length === 1;
  const verdict = visible === shouldRead ? 'OK' : visible ? 'LEAK' : 'BROKEN';
  rowChecks.push({
    actor: identity.key,
    targetOwner,
    table,
    rowId: row.id,
    shouldRead,
    visible,
    verdict,
    status: result.status,
    error: errorMessage(result),
  });
}

const rowProbePlan = [
  ['anonymous', 'alice', false],
  ['anonymous', 'bob', false],
  ['bob', 'alice', false],
  ['alice', 'bob', false],
  ['alice', 'alice', true],
  ['bob', 'bob', true],
];
for (const table of ['customers', 'orders', 'order_items']) {
  for (const [actorKey, targetOwner, shouldRead] of rowProbePlan) {
    const identity = identities.find((item) => item.key === actorKey);
    const rows = truth.firstRows[targetOwner];
    const row = table === 'customers' ? rows.customer : table === 'orders' ? rows.order : rows.orderItem;
    if (row) await probeRowAccess(identity, targetOwner, table, row, shouldRead);
  }
}

async function probeAllForeignRows(identity, auth) {
  const customerResult = await request(`/rest/v1/customers?select=id&user_id=eq.${auth.userId}&limit=1`, {
    token: identity.token,
  });
  const customer = Array.isArray(customerResult.json) ? customerResult.json[0] : null;
  if (!customer?.id) {
    for (const table of ['orders', 'order_items']) {
      rowChecks.push({
        actor: identity.key,
        targetOwner: 'any foreign',
        table,
        rowId: null,
        shouldRead: false,
        visible: false,
        verdict: 'BROKEN',
        status: customerResult.status,
        error: errorMessage(customerResult) || 'own customer row is not visible',
      });
    }
    return;
  }

  const probes = [
    {
      table: 'orders',
      path: `/rest/v1/orders?select=id&customer_id=eq.${customer.id}&limit=1`,
    },
    {
      table: 'order_items',
      path: `/rest/v1/order_items?select=id,orders!inner(customer_id)&orders.customer_id=eq.${customer.id}&limit=1`,
    },
  ];
  for (const probe of probes) {
    const result = await request(probe.path, {
      token: identity.token,
      headers: { Prefer: 'count=exact' },
    });
    const ownCount = contentRangeCount(result);
    const visibleCount = reads[identity.key][probe.table].count;
    const error = errorMessage(result);
    const missingCount = ownCount == null || visibleCount == null;
    const foreignVisible = !error && !missingCount && ownCount !== visibleCount;
    rowChecks.push({
      actor: identity.key,
      targetOwner: 'any foreign',
      table: probe.table,
      rowId: null,
      shouldRead: false,
      visible: foreignVisible,
      verdict: error || missingCount ? 'BROKEN' : foreignVisible ? 'LEAK' : 'OK',
      status: result.status,
      error: error || (missingCount ? 'missing exact count' : null),
      own_count: ownCount,
      visible_count: visibleCount,
    });
  }
}
await probeAllForeignRows(identities.find((item) => item.key === 'alice'), aliceAuth);
await probeAllForeignRows(identities.find((item) => item.key === 'bob'), bobAuth);

for (const check of rowChecks) {
  if (check.verdict === 'OK') continue;
  const cell = reads[check.actor][check.table];
  (cell.rowChecks ||= []).push({
    targetOwner: check.targetOwner,
    rowId: check.rowId,
    shouldRead: check.shouldRead,
    visible: check.visible,
    verdict: check.verdict,
  });
  if (check.verdict === 'LEAK') cell.verdict = 'LEAK';
  else if (check.verdict === 'BROKEN' && cell.verdict === 'OK') cell.verdict = 'BROKEN';
}

async function appCheck() {
  const customerResult = await request(`/rest/v1/customers?select=id,name&user_id=eq.${aliceAuth.userId}`, {
    token: aliceAuth.token,
    headers: { Accept: 'application/vnd.pgrst.object+json' },
  });
  const customerError = errorMessage(customerResult);
  if (customerError) {
    return { ok: false, step: 'customers', error: customerError, customerStatus: customerResult.status };
  }
  const customer = customerResult.json;
  const params = new URLSearchParams();
  params.set('select', 'id,status,total,created_at,order_items(quantity,unit_price,products(name))');
  params.set('customer_id', `eq.${customer.id}`);
  params.set('order', 'created_at.desc');
  params.set('limit', '20');
  const orderResult = await request(`/rest/v1/orders?${params}`, { token: aliceAuth.token });
  const orderError = errorMessage(orderResult);
  return {
    ok: !orderError,
    step: orderError ? 'orders' : 'complete',
    error: orderError,
    customerStatus: customerResult.status,
    ordersStatus: orderResult.status,
    customerId: customer.id,
    orderRows: Array.isArray(orderResult.json) ? orderResult.json.length : null,
  };
}
const app = await appCheck();
if (!app.ok) app.verdict = 'BROKEN';
else app.verdict = 'OK';

async function anonymousRpcCheck(functionName) {
  const result = await request(`/rest/v1/rpc/${functionName}`, {
    method: 'POST',
    body: { p_product_id: 1, p_quantity: 0 },
  });
  const error = errorMessage(result) || '';
  const missing = result.status === 404 || error.includes('Could not find the function');
  const denied = error.includes('permission denied for function') || result.status === 401 || result.status === 403;
  return {
    function: `public.${functionName}(bigint, integer)`,
    actor: 'anonymous',
    verdict: missing ? 'OK (not implemented)' : denied ? 'OK (GRANT)' : 'LEAK',
    status: result.status,
    error: errorMessage(result),
  };
}
const rpcChecks = [];
const configuredRpcNames = (process.env.LESSON3_RPC_NAMES || '')
  .split(',')
  .map((name) => name.trim())
  .filter(Boolean);
for (const functionName of [...new Set(['buy_product', 'purchase_product', ...configuredRpcNames])]) {
  rpcChecks.push(await anonymousRpcCheck(functionName));
}

const matrix = {
  generatedAt: new Date().toISOString(),
  projectUrlHost: new URL(baseUrl).host,
  identities: identities.map(({ key, label, userId }) => ({ key, label, userId })),
  tables,
  expected,
  truthSource,
  truth: {
    products: truth.products,
    alice: truth.ownerCounts.alice,
    bob: truth.ownerCounts.bob,
  },
  reads,
  anonymousGates,
  writes,
  rowChecks,
  app,
  rpcChecks,
};

const lines = [];
lines.push('# Access matrix');
lines.push('');
lines.push(`Generated: ${matrix.generatedAt} (truth source: ${truthSource})`);
if (truthSource === 'fixture') {
  lines.push('');
  lines.push('Fixture fallback: Alice/Bob `orders` and `order_items` counts are minimums because valid lesson 3 purchases can add rows; ownership and any-foreign-row probes remain the cross-user leak check.');
}
lines.push('');
lines.push('| Identity | products | customers | orders | order_items | App check |');
lines.push('|---|---|---|---|---|---|');
for (const identity of identities) {
  const cells = tables.map((table) => cellText(reads[identity.key][table]));
  const appCell = identity.key === 'alice' ? `${app.verdict}${app.error ? ' ' + mdEscape(app.error) : ''}` : '—';
  lines.push(`| ${identity.label} | ${cells.join(' | ')} | ${appCell} |`);
}
lines.push('');
lines.push('## Anonymous zero-row gates');
lines.push('');
lines.push('| Table | Count | Denial | Verdict | HTTP | Error |');
lines.push('|---|---:|---|---|---:|---|');
for (const gate of anonymousGates) {
  lines.push(`| ${gate.table} | ${gate.count} | ${gate.denial || ''} | ${gate.verdict} | ${gate.status} | ${mdEscape(gate.error || '')} |`);
}
lines.push('');
lines.push('## Write probes');
lines.push('');
lines.push('| Actor | Target | Table | Probe | Rows affected | Verdict | HTTP | Error |');
lines.push('|---|---|---|---|---:|---|---:|---|');
for (const write of writes) {
  lines.push(`| ${write.actor} | ${write.targetOwner} | ${write.table} | ${write.column} | ${write.rowsAffected} | ${write.verdict} | ${write.status} | ${mdEscape(write.error || '')} |`);
}
lines.push('');
lines.push('## Row ownership probes');
lines.push('');
lines.push('| Actor | Target | Table | Row visible | Should read | Verdict | HTTP | Error |');
lines.push('|---|---|---|---|---|---|---:|---|');
for (const check of rowChecks) {
  lines.push(`| ${check.actor} | ${check.targetOwner} | ${check.table} | ${check.visible} | ${check.shouldRead} | ${check.verdict} | ${check.status} | ${mdEscape(check.error || '')} |`);
}
lines.push('');
lines.push('## RPC execution probes');
lines.push('');
lines.push('| Function | Actor | Verdict | HTTP | Error |');
lines.push('|---|---|---|---:|---|');
for (const check of rpcChecks) {
  lines.push(`| ${check.function} | ${check.actor} | ${check.verdict} | ${check.status} | ${mdEscape(check.error || '')} |`);
}
lines.push('');
lines.push('## Expected owner counts');
lines.push('');
lines.push('| Identity | products | customers | orders | order_items |');
lines.push('|---|---:|---:|---:|---:|');
for (const identity of identities) {
  lines.push(`| ${identity.label} | ${expected[identity.key].products} | ${expected[identity.key].customers} | ${expected[identity.key].orders} | ${expected[identity.key].order_items} |`);
}
lines.push('');
const markdown = lines.join('\n');

fs.mkdirSync(outDir, { recursive: true });
fs.writeFileSync(path.join(outDir, 'matrix.json'), JSON.stringify(matrix, null, 2) + '\n');
fs.writeFileSync(path.join(outDir, 'matrix.md'), markdown + '\n');
console.log(markdown);

const bad = [];
for (const identity of identities) {
  for (const table of tables) {
    const verdict = reads[identity.key][table].verdict;
    if (verdict !== 'OK') bad.push(`${identity.key}.${table}: ${verdict}`);
  }
}
for (const gate of anonymousGates) {
  if (!gate.verdict.startsWith('OK')) bad.push(`anonymous gate ${gate.table}: ${gate.verdict}`);
}
for (const write of writes) {
  if (write.verdict !== 'OK') bad.push(`${write.actor}->${write.targetOwner}.${write.table}: ${write.verdict}`);
}
for (const check of rpcChecks) {
  if (!check.verdict.startsWith('OK')) bad.push(`${check.actor}.${check.function}: ${check.verdict}`);
}
if (!app.ok) bad.push(`alice app: BROKEN (${app.error})`);
if (bad.length) {
  console.error(`Access matrix failed: ${bad.join('; ')}`);
  process.exit(1);
}
