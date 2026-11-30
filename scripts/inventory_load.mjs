#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

function configFromEnv() {
  return {
    baseUrl: (process.env.SUPABASE_URL || '').replace(/\/$/, ''),
    publishableKey: process.env.SUPABASE_PUBLISHABLE_KEY || process.env.SUPABASE_ANON_KEY,
    password: process.env.DEMO_USER_PASSWORD,
  };
}

async function request(config, pathname, { token = null, method = 'GET', body = null, headers = {}, key = config.publishableKey } = {}) {
  const started = performance.now();
  const res = await fetch(config.baseUrl + pathname, {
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
  return { status: res.status, json, text, durationMs: Math.round((performance.now() - started) * 1000) / 1000 };
}

function errorMessage(result) {
  return result.json?.message || result.json?.msg || result.json?.hint || result.text || `HTTP ${result.status}`;
}

export async function signIn(config, email) {
  let lastError = null;
  for (let attempt = 0; attempt < 5; attempt += 1) {
    const result = await request(config, '/auth/v1/token?grant_type=password', {
      method: 'POST',
      body: { email, password: config.password },
    });
    if (result.status < 400 && result.json?.access_token) {
      return { email, token: result.json.access_token, userId: result.json.user.id };
    }
    lastError = `Could not sign in as ${email}: ${errorMessage(result)}`;
    if (!errorMessage(result).includes('rate limit')) break;
    await new Promise((resolve) => setTimeout(resolve, 5000 * (attempt + 1)));
  }
  throw new Error(lastError || `Could not sign in as ${email}`);
}

export async function fetchInventoryProduct(config) {
  const productParams = new URLSearchParams({
    select: 'id,name,price,stock',
    name: 'eq.Inventory Race Widget',
    limit: '1',
  });
  const productResult = await request(config, `/rest/v1/products?${productParams}`);
  if (productResult.status >= 400 || !Array.isArray(productResult.json) || !productResult.json[0]?.id) {
    throw new Error(`Could not fetch Inventory Race Widget: ${errorMessage(productResult)}`);
  }
  return productResult.json[0];
}

export async function prepareInventoryLoad(config = configFromEnv(), buyerCount = 30) {
  if (!config.baseUrl || !config.publishableKey || !config.password) {
    throw new Error('Missing SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY/SUPABASE_ANON_KEY, or DEMO_USER_PASSWORD');
  }
  const product = await fetchInventoryProduct(config);
  const sessions = [];
  for (let i = 1; i <= buyerCount; i += 1) {
    const email = `buyer${String(i).padStart(2, '0')}@example.com`;
    sessions.push(await signIn(config, email));
  }
  return { config, product, sessions, buyerCount };
}

async function rpc(config, fn, args, token) {
  return request(config, `/rest/v1/rpc/${fn}`, {
    method: 'POST',
    token,
    body: args,
  });
}

async function buyOnce(context, session, startAt, splitMode, quantity, rpcName, purchaseAdapter) {
  const { config, product } = context;
  while (Date.now() < startAt) await new Promise((resolve) => setTimeout(resolve, 1));
  const started = performance.now();
  const args = { p_product_id: product.id, p_quantity: quantity };
  try {
    if (purchaseAdapter) {
      const outcome = await purchaseAdapter.purchase({
        config,
        product,
        session,
        quantity,
        args,
        request,
        rpc,
        errorMessage,
      });
      const durationMs = Math.round((performance.now() - started) * 1000) / 1000;
      return {
        email: session.email,
        user_id: session.userId,
        result: outcome?.result || 'error',
        stage: outcome?.stage,
        http_status: outcome?.http_status ?? null,
        error: outcome?.error,
        response: outcome?.response ?? outcome,
        duration_ms: durationMs,
      };
    }
    if (!splitMode) {
      const result = await rpc(config, rpcName, args, session.token);
      const durationMs = Math.round((performance.now() - started) * 1000) / 1000;
      if (result.status >= 400) {
        const message = errorMessage(result);
        const soldOut = message.toLowerCase().includes('insufficient stock');
        return { email: session.email, user_id: session.userId, result: soldOut ? 'sold_out' : 'error', http_status: result.status, error: message, response: result.json, duration_ms: durationMs };
      }
      const outcome = result.json?.status || (result.json?.order_id != null ? 'ok' : 'error');
      return { email: session.email, user_id: session.userId, result: outcome, http_status: result.status, response: result.json, duration_ms: durationMs };
    }

    const created = await rpc(config, 'create_order', args, session.token);
    if (created.status >= 400) {
      const durationMs = Math.round((performance.now() - started) * 1000) / 1000;
      return { email: session.email, user_id: session.userId, result: 'error', stage: 'create_order', http_status: created.status, error: errorMessage(created), response: created.json, duration_ms: durationMs };
    }
    const decremented = await rpc(config, 'decrement_stock', args, session.token);
    const durationMs = Math.round((performance.now() - started) * 1000) / 1000;
    if (decremented.status >= 400) {
      return { email: session.email, user_id: session.userId, result: 'error', stage: 'decrement_stock', http_status: decremented.status, error: errorMessage(decremented), response: { create_order: created.json, decrement_stock: decremented.json }, duration_ms: durationMs };
    }
    if (decremented.json?.status === 'sold_out') {
      return { email: session.email, user_id: session.userId, result: 'sold_out', stage: 'decrement_stock', http_status: decremented.status, response: { create_order: created.json, decrement_stock: decremented.json }, duration_ms: durationMs };
    }
    return {
      email: session.email,
      user_id: session.userId,
      result: decremented.json?.status || 'error',
      stage: 'complete',
      http_status: decremented.status,
      response: {
        status: decremented.json?.status,
        order_id: created.json?.order_id,
        remaining_stock: decremented.json?.remaining_stock,
        create_order: created.json,
        decrement_stock: decremented.json,
      },
      duration_ms: durationMs,
    };
  } catch (error) {
    const durationMs = Math.round((performance.now() - started) * 1000) / 1000;
    return { email: session.email, user_id: session.userId, result: 'error', error: error.message, duration_ms: durationMs };
  }
}

export async function runInventoryLoad(context, outDir, { splitMode = false, quantity = 1, rpcName = 'buy_product', purchaseAdapter = null } = {}) {
  await Promise.all(context.sessions.map((session) => request(context.config, '/rest/v1/products?select=id&limit=1', { token: session.token })));
  const startAt = Date.now() + 250;
  const attempts = await Promise.all(context.sessions.map((session) => buyOnce(context, session, startAt, splitMode, quantity, rpcName, purchaseAdapter)));
  const summary = {
    success_count: attempts.filter((attempt) => attempt.result === 'ok').length,
    sold_out_count: attempts.filter((attempt) => attempt.result === 'sold_out').length,
    error_count: attempts.filter((attempt) => attempt.result === 'error').length,
  };
  const payload = {
    generated_at: new Date().toISOString(),
    mode: purchaseAdapter ? `custom-adapter:${purchaseAdapter.name || 'purchase'}` : splitMode ? 'split-create-order-then-decrement-stock' : `${rpcName}-rpc`,
    product: context.product,
    initial_stock: 10,
    quantity,
    buyer_count: context.buyerCount,
    start_at: new Date(startAt).toISOString(),
    summary,
    attempts,
  };
  fs.mkdirSync(outDir, { recursive: true });
  fs.writeFileSync(path.join(outDir, 'attempts.json'), JSON.stringify(payload, null, 2) + '\n');
  return payload;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const outDir = process.argv[2] || '.';
  try {
    const context = await prepareInventoryLoad();
    const payload = await runInventoryLoad(context, outDir, { splitMode: process.env.INVENTORY_SPLIT_MODE === '1' });
    console.log(JSON.stringify({ product_id: context.product.id, ...payload.summary }, null, 2));
  } catch (error) {
    console.error(error.stack || error.message || error);
    process.exit(1);
  }
}
