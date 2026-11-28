# Devin as DBA — Lesson 1: missing indexes

A public learning demo that shows how database evidence—not guesswork—turns a slow workload into a fast one. The demo database contains 100k customers, 5k products, 1M orders, and 2M order items on a Supabase Free project. The tables start with primary keys only; the workload is then diagnosed with `pg_stat_statements` and `EXPLAIN (ANALYZE, BUFFERS)`, and fixed with the smallest justified set of indexes.

## What the demo shows

- A live dashboard polling four realistic read queries once per second.
- Query latency before and after adding indexes.
- Index markers appearing on the chart as indexes are created.
- The current indexes and the slowest statements from `pg_stat_statements`.
- A `#summary` view with median latency and speedup for each query.

## Repository layout

- `sql/setup.sql` — schema and demo data. Primary keys only; no secondary indexes.
- `sql/workload.pgbench` — the four application queries with random parameters.
- `sql/reset_indexes.sql` — drops non-primary-key demo indexes and resets statement statistics.
- `supabase/functions/metrics/index.ts` — read-only Edge Function used by the dashboard.
- `docs/` — static GitHub Pages dashboard.
- `supabase/migrations/` — evidence-backed index migration.
- `media/` — recorded fix video and screenshots.
- `REPORT.md` — measurements, plans, index evidence, and index sizes.

## Safety and limits

This is a dedicated disposable demo project. The Edge Function is read-only and has a 3 second statement timeout. The browser stops polling after 5 minutes and only polls while its tab is visible. The database URL, database password, and Supabase access token must never be committed. Only the public anon key and function URL belong in `docs/config.js`.

## Reproduce it on your own free Supabase project

### 1. Create the project and collect configuration

Create a new Supabase project. Copy:

- project reference: **Settings → General → Reference ID**
- database URI: **Settings → Database → Connection string → Shared pooler → Session mode**, port `5432`
- anon public key: **Settings → API Keys**
- personal access token: [Supabase account tokens](https://supabase.com/dashboard/account/tokens)

Put the database URI in `SUPABASE_DB_URL`, the token in `SUPABASE_ACCESS_TOKEN`, the project ref in `SUPABASE_PROJECT_REF`, and the anon key in `SUPABASE_ANON_KEY`.

### 2. Load the demo data

```bash
psql "$SUPABASE_DB_URL" -f sql/setup.sql
```

This inserts about 250 MB of demo data and can take a minute or more on a free project.

Make sure `pg_stat_statements` is available. If needed, enable it in **Database → Extensions** or with:

```sql
create extension if not exists pg_stat_statements;
```

### 3. Deploy the Edge Function

Install the Supabase CLI, then run:

```bash
supabase login --token "$SUPABASE_ACCESS_TOKEN"
supabase functions deploy metrics --remote="$SUPABASE_PROJECT_REF" --use-api
```

If the database URL secret is missing, set it as an Edge Function secret:

```bash
supabase secrets set SUPABASE_DB_URL="$SUPABASE_DB_URL" --remote="$SUPABASE_PROJECT_REF"
```

### 4. Publish the dashboard

Edit `docs/config.js`:

```js
window.DEVIN_DBA_CONFIG = {
  functionUrl: "https://<project-ref>.supabase.co/functions/v1/metrics?forceFunctionRegion=<database-region>",
  anonKey: "<anon public key>"
};
```

Publish `docs/` with GitHub Pages. The first time only, open the repository **Settings → Pages → Build and deployment → Source** and choose **GitHub Actions**. Later deployments run automatically through `.github/workflows/pages.yml`. Do not commit the database URL or access token.

### 5. Capture the baseline

```bash
psql "$SUPABASE_DB_URL" -f sql/reset_indexes.sql
pgbench "$SUPABASE_DB_URL" -n -f sql/workload.pgbench -T 60 -c 6
```

Then inspect `pg_stat_statements` and run `EXPLAIN (ANALYZE, BUFFERS)` for each slow statement with realistic parameters. Every index in the final migration should cite this evidence.

### 6. Apply the evidence-backed indexes

Apply the migration in `supabase/migrations/`, repeat the measurements, and compare the results in `REPORT.md` and `docs/results.json`.

## Video

`media/lesson1.mp4` records the index fix while the dashboard is under a 6-client `pgbench` load. `media/before.png`, `media/after.png`, and `media/summary.png` capture the slow state, fixed state, and comparison view.
