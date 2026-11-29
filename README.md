# Database Gotchas #1: Missing indexes

Database Gotchas is a series that demonstrates one common database pitfall at a time through experiments. In this lesson, Devin is the AI agent used to run the experiment, measure the database evidence, and apply the fix.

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
- `docs/` — static video-first GitHub Pages publication.
- `live-dashboard/` — original live dashboard implementation used to produce the recording.
- `supabase/migrations/` — evidence-backed index migration.
- `media/` — recorded fix video and screenshots.
- `REPORT.md` — measurements, plans, index evidence, and index sizes.

## Lesson 2 demo users

Lesson 2 uses `alice@example.com` and `bob@example.com`. Create or recreate them only through the Supabase Auth Admin API; never insert into `auth.users` directly. Set `SUPABASE_URL`, `SUPABASE_SECRET_KEY`, and `DEMO_USER_PASSWORD`, then run:

```bash
ids=$(node scripts/create_demo_users.mjs) &&
  ALICE_ID=$(printf '%s\n' "$ids" | sed -n 's/^ALICE_ID=//p') &&
  BOB_ID=$(printf '%s\n' "$ids" | sed -n 's/^BOB_ID=//p') &&
  test -n "$ALICE_ID" && test -n "$BOB_ID"
```

The script deletes existing demo users with those addresses, recreates them with confirmed email, and prints shell assignments for their user ids. Use those assignments when resetting the lesson state:

```bash
psql "$SUPABASE_DB_URL" \
  -v alice_id="$ALICE_ID" \
  -v bob_id="$BOB_ID" \
  -f sql/setup_lesson2.sql
```

`SUPABASE_SECRET_KEY` is a server-only service key. Never commit it or put it in browser code.

## Safety and limits

This is a dedicated disposable demo project. The Edge Function is read-only and has a 3 second statement timeout. The browser stops polling after 5 minutes and only polls while its tab is visible. The database URL, database password, and Supabase access token must never be committed. Only the public anon key and function URL belong in `live-dashboard/config.js` when intentionally reproducing the live dashboard.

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

### 4. Publish the static video page

The public `docs/` page is static and makes no database requests. The Pages workflow copies `media/lesson1.mp4` and the screenshots into the deployment artifact. To reproduce the original live dashboard locally or on a separate deployment, edit `live-dashboard/config.js`:

```js
window.DEVIN_DBA_CONFIG = {
  functionUrl: "https://<project-ref>.supabase.co/functions/v1/metrics?forceFunctionRegion=<database-region>",
  anonKey: "<anon public key>"
};
```

Publish `docs/` with GitHub Pages. The first time only, open the repository **Settings → Pages → Build and deployment → Source** and choose **GitHub Actions**. Later deployments run automatically through `.github/workflows/pages.yml`. Do not commit the database URL or access token. Do not publish `live-dashboard/config.js` unless you intentionally want a live polling deployment.

### 5. Capture the baseline

```bash
psql "$SUPABASE_DB_URL" -f sql/reset_indexes.sql
pgbench "$SUPABASE_DB_URL" -n -f sql/workload.pgbench -T 60 -c 6
```

Then inspect `pg_stat_statements` and run `EXPLAIN (ANALYZE, BUFFERS)` for each slow statement with realistic parameters. Every index in the final migration should cite this evidence.

### 6. Apply the evidence-backed indexes

Apply the migration in `supabase/migrations/`, repeat the measurements, and compare the results in `REPORT.md` and `live-dashboard/results.json`.

## Video

`media/lesson1.mp4` records the index fix, `media/lesson1-60s.mp4` is a 59.760-second cut for sharing on X, and `media/lesson1-60s-ja.mp4` adds Japanese telops. The Japanese static page is published under `/ja/`. The full video records it while the dashboard is under a 6-client `pgbench` load. The public GitHub Pages site embeds both videos without polling the database. `media/before.png`, `media/after.png`, and `media/summary.png` capture the slow state, fixed state, and comparison view.

### Re-recording

`scripts/record_fix.js` drives the original live dashboard, not the static Pages home. It does not reset indexes or start the load itself. Serve `live-dashboard/` separately, reset the database, start a long-running workload, then pass the local dashboard URL as `PAGE_URL`:

Prerequisites: run `npm install` for `playwright-core`, install FFmpeg, and install Chrome. If Chrome is not `/home/ubuntu/.local/bin/google-chrome`, set `CHROME_PATH` to its binary.

```bash
python3 -m http.server -d live-dashboard 8088 &
psql "$SUPABASE_DB_URL" -f sql/reset_indexes.sql
pgbench "$SUPABASE_DB_URL" -n -f sql/workload.pgbench -T 300 -c 6 &
sleep 30
PAGE_URL=http://127.0.0.1:8088/ SUPABASE_DB_URL="$SUPABASE_DB_URL" MIGRATION_PATH=supabase/migrations/20261128115830_add_indexes.sql node scripts/record_fix.js
```

The static production URL will not work because it intentionally has no live `connectionState` or polling UI.
