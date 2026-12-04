#!/usr/bin/env node
import fs from 'node:fs';
import postgres from 'postgres';

const baseUrl = (process.env.SUPABASE_URL || '').replace(/\/$/, '');
const secretKey = process.env.SUPABASE_SECRET_KEY || process.env.SUPABASE_SERVICE_ROLE_KEY;
const password = process.env.DEMO_USER_PASSWORD;
const dbUrl = process.env.SUPABASE_DB_URL;
const outFile = process.argv[2];

if (!baseUrl || !secretKey || !password || !dbUrl) {
  console.error('Missing SUPABASE_URL, SUPABASE_SECRET_KEY, DEMO_USER_PASSWORD, or SUPABASE_DB_URL');
  process.exit(2);
}

const buyers = Array.from({ length: 30 }, (_, i) => {
  const n = String(i + 1).padStart(2, '0');
  return { email: `buyer${n}@example.com`, name: `Buyer ${n}` };
});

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
  const users = [];
  for (let page = 1; page <= 20; page += 1) {
    const result = await admin(`/users?page=${page}&per_page=200`);
    const batch = Array.isArray(result) ? result : result?.users || [];
    users.push(...batch);
    if (batch.length < 200) break;
  }
  return users;
}

const existingUsers = await listUsers();
const mapping = [];
for (const buyer of buyers) {
  const existing = existingUsers.find((user) => user.email?.toLowerCase() === buyer.email);
  let user = existing;
  if (existing) {
    const result = await admin(`/users/${existing.id}`, {
      method: 'PUT',
      body: { password, email_confirm: true },
    });
    user = result?.user || result || existing;
  } else {
    const result = await admin('/users', {
      method: 'POST',
      body: {
        email: buyer.email,
        password,
        email_confirm: true,
      },
    });
    user = result?.user || result;
  }
  if (!user?.id) throw new Error(`Admin API did not return a user id for ${buyer.email}`);
  mapping.push({ ...buyer, user_id: user.id });
}

const sql = postgres(dbUrl, { prepare: false, ssl: 'require', max: 1 });
try {
  const emails = mapping.map((buyer) => buyer.email);
  const rows = await sql`
    select id, email, user_id
    from public.customers
    where email = any(${emails})
  `;
  const existingByEmail = new Map(rows.map((row) => [row.email.toLowerCase(), row]));
  for (const buyer of mapping) {
    const existing = existingByEmail.get(buyer.email);
    if (!existing) {
      await sql`
        insert into public.customers (email, name, country, created_at, user_id)
        values (${buyer.email}, ${buyer.name}, 'JP', now(), ${buyer.user_id})
      `;
    } else if (existing.user_id !== buyer.user_id) {
      await sql`
        update public.customers
           set user_id = ${buyer.user_id}, name = ${buyer.name}
         where id = ${existing.id}
      `;
    }
  }
  const finalRows = await sql`
    select id, email, name, user_id
    from public.customers
    where email = any(${emails})
    order by email
  `;
  if (finalRows.length !== buyers.length) {
    throw new Error(`expected ${buyers.length} lesson 3 customer rows, found ${finalRows.length}`);
  }
  const output = finalRows.map((row) => ({
    customer_id: Number(row.id),
    email: row.email,
    name: row.name,
    user_id: row.user_id,
  }));
  if (outFile) fs.writeFileSync(outFile, JSON.stringify(output, null, 2) + '\n');
  console.log(`lesson3 buyers ready: ${output.length}`);
} finally {
  await sql.end();
}
