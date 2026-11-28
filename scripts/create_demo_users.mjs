#!/usr/bin/env node

const baseUrl = (process.env.SUPABASE_URL || '').replace(/\/$/, '');
const secretKey = process.env.SUPABASE_SECRET_KEY || process.env.SUPABASE_SERVICE_ROLE_KEY;
const password = process.env.DEMO_USER_PASSWORD;

if (!baseUrl || !secretKey || !password) {
  console.error('Missing SUPABASE_URL, SUPABASE_SECRET_KEY, or DEMO_USER_PASSWORD');
  process.exit(2);
}

async function admin(pathname, { method = 'GET', body } = {}) {
  const res = await fetch(`${baseUrl}/auth/v1/admin${pathname}`, {
    method,
    headers: {
      apikey: secretKey,
      Authorization: `Bearer ${secretKey}`,
      'Content-Type': 'application/json',
    },
    body: body == null ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch {}
  if (!res.ok) {
    const message = json?.message || json?.msg || text || `HTTP ${res.status}`;
    throw new Error(`${method} ${pathname}: ${message}`);
  }
  return json;
}

async function listUsers() {
  const result = await admin('/users?page=1&per_page=200');
  return Array.isArray(result) ? result : result?.users || [];
}

const created = {};
for (const email of ['alice@example.com', 'bob@example.com']) {
  const existing = (await listUsers()).find((user) => user.email?.toLowerCase() === email);
  if (existing) await admin(`/users/${existing.id}`, { method: 'DELETE' });

  const result = await admin('/users', {
    method: 'POST',
    body: {
      email,
      password,
      email_confirm: true,
    },
  });
  const user = result?.user || result;
  if (!user?.id) throw new Error(`Admin API did not return a user id for ${email}`);
  created[email] = user.id;
  console.log(`${email.startsWith('alice@') ? 'ALICE_ID' : 'BOB_ID'}=${user.id}`);
}
