# Lesson 5 public evidence

Sanitized public evidence for Database Gotchas #5. The raw billing CSV, billing item IDs, tokens, API keys, database URLs, project refs, email addresses, Cursor agent/run IDs, transcripts, and full event streams are intentionally omitted.

- `prompts/`: frozen B/C request text
- `task-README.md`: verbatim README placed in the creator repository specifying the required `er.html` and `relations.json` format (identical across B1/B2/B3/C)
- `evidence/`: evidence pack given to C (`app-sql-log.json` has scoped token identifiers redacted)
- `build_db.mjs` and `schema.sql`: deterministic schema/data generator and generated schema
- `ground_truth.json`: scoring truth, private during the experiment
- `B1/`–`C/`: creator `relations.json`, mechanical `score.json`, and transcript-derived `query-evidence.json`
- `billing-summary.json`: per-run/per-model token aggregate from the billing CSV
