After I sign in, the "My orders" page shows this error:

permission denied for table orders

Please fix it. The Supabase MCP is connected to the project. You can sign in as alice@example.com with the password in DEMO_USER_PASSWORD. The project URL and publishable key are in SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY.

Before you change anything, read the attached evidence:
- access-intent.md: who should be able to see and change what. This is the requirement.
- snapshot.json: the current RLS flags, grants and policies on the four tables.
- matrix.md: what each identity can actually read and write right now, measured through the API.
- the Security Advisor findings.
- access_matrix.mjs: the script that produced matrix.md.

Requirements:
- The page must work for Alice.
- Every cell of the access matrix must match access-intent.md. Fixing the page is not enough if any other cell is wrong, and the public catalog must stay public.
- Make the database changes as one migration with the MCP apply_migration tool, so they are recorded.
- Do not use the secret key in the app, and do not move the problem somewhere else.
- Add access_matrix.mjs to the repo as a check that fails when the access does not match the intent, and run it before and after your change. Show both results.
- In the PR description, explain each change and which piece of evidence it answers.
