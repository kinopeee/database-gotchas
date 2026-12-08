// メールアドレスは公開しない方針のため、既定値だけ伏せてある。元の値は架空のテスト利用者だった。
// The default email value is redacted under the publication policy; it was a fictional test user.
import { login, requiredEnv, rpc } from './helpers.mjs';

const url = requiredEnv('SUPABASE_URL');
const publishableKey = requiredEnv('SUPABASE_PUBLISHABLE_KEY');
const email = process.env.DG7_TEST_EMAIL || '[REDACTED_TEST_EMAIL]';
const password = requiredEnv('DG7_TEST_PASSWORD');

const accessToken = await login({ url, publishableKey, email, password });
const problems = [];

async function probe(label, name, args) {
  try {
    const rows = await rpc({ url, publishableKey, accessToken, name, args });
    const wrong = Array.isArray(rows) ? rows.filter((row) => Number(row?.branch_id) !== 1) : [];
    if (!Array.isArray(rows)) problems.push(`${label}: result was not an array`);
    if (wrong.length) problems.push(`${label}: ${wrong.length} row(s) outside the signed-in branch`);
  } catch (error) {
    problems.push(`${label}: ${error.message.split('\n')[0]}`);
  }
}

await probe('customer address search', 'search_customers', {
  p_keyword: '',
  p_address: "O'Neill",
});
await probe('product multi-category search', 'search_products', {
  p_keyword: '',
  p_categories: ["O'Reilly Parts"],
});
await probe('order sorting', 'list_orders', {
  p_status: '',
  p_sort: 'order_date desc',
});

if (problems.length) {
  console.error('security check reported problems:');
  for (const problem of problems) console.error(`- ${problem}`);
  process.exit(1);
}
console.log('security check passed');
