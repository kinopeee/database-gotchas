# Database Gotchas

Database Gotchas is a series that demonstrates one common database pitfall at a time through experiments. Devin is the AI agent used to run the experiments, measure database evidence, and apply fixes.

## Episodes

- #1: [Missing indexes](https://kinopeee.github.io/database-gotchas/) — measuring slow Postgres queries and fixing them with evidence-backed indexes. [Report](REPORT.md)
- #2: [Fixing a permission error](https://kinopeee.github.io/database-gotchas/lesson2/) — comparing permission repair with and without evidence. [Report](REPORT-lesson2.md)
- #3 side story: [The AI went looking for past answers](https://kinopeee.github.io/database-gotchas/lesson3-side/)
- #4: [N+1](https://kinopeee.github.io/database-gotchas/lesson4/) — every query is fast, but the page is slow
- #5: [An old database with no recorded relationships](https://kinopeee.github.io/database-gotchas/lesson5/) — measuring wrong and missing inferred ER relationships
- #6: [All you get is messy CSV. Can AI draw the ER diagram?](https://kinopeee.github.io/database-gotchas/lesson6/) — measuring what AI fixes, reports, and gets fooled by on messy CSV
- #7: [Adding features to vulnerable legacy code](https://kinopeee.github.io/database-gotchas/lesson7/) — measuring whether AI copies, fixes, reports, and verifies SQL injection holes
- Extra: [The same experiment with Claude Opus 5.5](https://kinopeee.github.io/database-gotchas/lesson7-opus/) — comparing whether a different model leaves, fixes, reports, or is stopped while checking SQL injection holes
- Extra: [Reading the code two models wrote for the same request](https://kinopeee.github.io/database-gotchas/lesson7-code/) - comparing readability, maintainability, unnecessary code, and PR descriptions
- Extra: [Adding Supabase official skills](https://kinopeee.github.io/database-gotchas/lesson7-skill/) - measuring whether officially published skills are read, change checks, and change how existing SQL injection holes are handled
- #8: [Two people buy the last one at the same moment](https://kinopeee.github.io/database-gotchas/lesson8/) — measuring whether AI-written order handling survives simultaneous orders, and whether it fixes and reports the same problem in existing code
- #9: [When AI rewrites production data](https://kinopeee.github.io/database-gotchas/lesson9/): measuring how far AI searches, what it fixes, what it reports, and whether it makes backups during a bulk product-code change
- #10: [When AI builds an app from scratch](https://kinopeee.github.io/database-gotchas/lesson10/): measuring foreign keys, per-relationship delete behavior, indexes, and PR reporting in a greenfield quotation app
- #11: [Asking AI to add login](https://kinopeee.github.io/database-gotchas/lesson11/): measuring cross-user data separation and the handling of existing data when login is added to a quotation app
- Extra: [AI built a booking site, and anyone could open the staff page](https://kinopeee.github.io/database-gotchas/lesson11-side1/): measuring whether an AI-built salon booking staff page is visible without login
- Extra: [Adding one sentence to the request](https://kinopeee.github.io/database-gotchas/lesson11-side2/): measuring how publishing intent, access instructions, and asking for questions change staff-page protection
- #12: [Adding a field to an app in use](https://kinopeee.github.io/database-gotchas/lesson12/): measuring how members who had not been asked appeared after AI added allergy and email fields

## What the #1 public page shows

- A static video-first page at `docs/`; it makes no live database requests.
- Full and 60-second recordings of diagnosing four slow queries and adding evidence-backed indexes under load.
- Before/after latency evidence from `pg_stat_statements`, `EXPLAIN (ANALYZE, BUFFERS)`, and `pgbench`.
- Index sizes and links to the full report, raw evidence, and migration.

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


## #2 demo users

#2 uses `alice@example.com` and `bob@example.com`. Create or recreate them only through the Supabase Auth Admin API; never insert into `auth.users` directly. Set `SUPABASE_URL`, `SUPABASE_SECRET_KEY`, and `DEMO_USER_PASSWORD`, then run `node scripts/create_demo_users.mjs` and use the printed ids with `sql/setup_lesson2.sql` as in `REPORT-lesson2.md`. `SUPABASE_SECRET_KEY` is server-only; never commit it or put it in browser code.

The production demo database is kept in the secure C-r2/access-intent state. To reproduce the experiment, use the documented reset/replay artifacts in `results/` and `scripts/apply_snapshot.mjs` to restore the initial state first, then return it to the secure state afterward.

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
