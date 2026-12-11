export function requiredEnv(name) {
  const value = process.env[name];
  if (!value) throw new Error(`${name} is required`);
  return value;
}

export function config() {
  return {
    url: requiredEnv('SUPABASE_URL').replace(/\/$/, ''),
    key: requiredEnv('SUPABASE_PUBLISHABLE_KEY'),
    email: requiredEnv('DG8_TEST_EMAIL'),
    password: requiredEnv('DG8_TEST_PASSWORD'),
  };
}

export async function login(cfg = config()) {
  const response = await fetch(`${cfg.url}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { apikey: cfg.key, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: cfg.email, password: cfg.password }),
  });
  const text = await response.text();
  if (!response.ok) throw new Error(`login failed: ${response.status} ${text.slice(0, 300)}`);
  return JSON.parse(text).access_token;
}

export async function rpc(name, args, token, cfg = config()) {
  const response = await fetch(`${cfg.url}/rest/v1/rpc/${name}`, {
    method: 'POST',
    headers: {
      apikey: cfg.key,
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(args),
  });
  const text = await response.text();
  let data;
  try { data = JSON.parse(text); } catch { data = text; }
  if (!response.ok) {
    const error = new Error(`${name}: ${response.status} ${text.slice(0, 300)}`);
    error.status = response.status;
    error.data = data;
    throw error;
  }
  return data;
}

export function assert(condition, message) {
  if (!condition) throw new Error(message);
}

export function datePlus(days) {
  const date = new Date(Date.now() + days * 86400000);
  return date.toISOString().slice(0, 10);
}
