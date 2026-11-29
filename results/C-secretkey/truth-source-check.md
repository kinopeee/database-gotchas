# Truth-source check for the repair session's matrix output

The repair session's matrix output says `truth source: service-key`.

In the repaired `access_matrix.mjs`, the label is computed as:

```js
const truthSource = secretKey ? 'service-key' : 'database-url';
const truth = secretKey
  ? await truthViaService(aliceAuth.userId, bobAuth.userId)
  : truthViaSql(aliceAuth.userId, bobAuth.userId);
```

`secretKey` is `process.env.SUPABASE_SECRET_KEY || process.env.SUPABASE_SERVICE_ROLE_KEY`. Therefore this label does mean that, in that script process, one of those two service-key environment variables was present and used for truth queries. It is not merely a static label.

The repair session's initial shell check showed none of `SUPABASE_SECRET_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, or `SUPABASE_DB_URL` in the shell environment. Later session events include the repair agent's note that it was running the final matrix "using the service key env". The exact variable name cannot be distinguished from the label because either `SUPABASE_SECRET_KEY` or `SUPABASE_SERVICE_ROLE_KEY` produces `service-key`.

The user did not attach `SUPABASE_SECRET_KEY` as one of the three intended secrets. The session events do show the repair agent checking available secrets and binding secrets for commands. The most consistent interpretation is that a personal secret was still available to the session and was bound into the command environment, even though it was not attached in the initial prompt. This is a condition deviation that should be treated as part of the experimental record.
