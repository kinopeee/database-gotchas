# Lesson 4 public evidence

This directory contains the public subset of the N+1 experiment evidence. It is a sanitized selection, not the complete private experiment record.

Included:

- the two frozen prompts;
- the evidence-pack files given to run C, except the large raw `baseline-bench.json` output;
- per-run benchmark summaries and median baseline/after request waterfalls;
- PR diffs for B1, B2, B3, and C;
- database migration SQL captured after each run;
- post-run view/function/index listings.

Redactions and omissions:

- Supabase project refs are replaced with `[redacted-project-ref]`.
- The operator email embedded in Supabase migration metadata is redacted.
- Tokens, API keys, database URLs, publishable keys, full Cursor session event streams, and full transcripts are not published.
- The large raw baseline checker output is represented by `bench-summary.json` and the median-run waterfall files.

The evidence files are records of disposable experimental projects that have since been deleted.
