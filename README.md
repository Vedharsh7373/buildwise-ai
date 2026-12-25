# BuildWise – Three-page Vercel starter

## Pages
- `index.html` – company login and registration. Includes password login and “Keep me signed in on this device”.
- `index3.html` – existing company dashboard, preserving its project, worker, material, task, problem, payment, cloud-file and report features.
- `index2.html` – password-protected client portal with its own “Keep me signed in” option. It only displays projects explicitly assigned to the client account.

## Deploy
1. Create a Supabase project.
2. Run all of `schema.sql` in Supabase SQL Editor.
3. In Supabase Auth, configure email confirmation and password policy.
4. Deploy this folder to Vercel.
5. Set Vercel environment variables for the Production and Preview environments you use:
   - `SUPABASE_URL` = `https://winezdqatvzojjrrcxkj.supabase.co`
   - `SUPABASE_PUBLISHABLE_KEY` = your `sb_publishable_...` key
   - `SUPABASE_JWKS_URL` = `https://winezdqatvzojjrrcxkj.supabase.co/auth/v1/.well-known/jwks.json`
   - Optional MailerSend: `MAILERSEND_API_KEY`, `MAILERSEND_FROM_EMAIL`, `MAILERSEND_FROM_NAME`
6. Redeploy after setting environment variables.

The API uses `@supabase/server` in user-auth mode. It verifies each incoming Bearer token using the project's JWKS and creates a user-scoped client that respects Row Level Security. This app does not currently need `SUPABASE_SECRET_KEY`: no endpoint uses an elevated admin client. Never add a secret key to frontend files. If you later add an admin-only server task, set the secret key only as a Vercel server environment variable and review that task's authorization separately.

## Client accounts
Client portal sign-in uses Supabase Auth email/password. A client must have a `company_members` row with role `client` and an explicit row in `client_project_access` for every project they may view. Do not make a client an owner/manager. The new endpoint `/api/client/projects` filters project data server-side using these grants.

For initial testing, create a client Auth user in Supabase Authentication, then add the matching membership and project grant rows through the Supabase SQL Editor using the real UUID and IDs. A self-service client invitation/creation screen and client messaging/update publishing workflow are not included in this starter yet.

## Session behavior
The login checkbox controls where the Supabase browser session is stored: checked means persistent browser storage; unchecked means session-only storage. Supabase manages refresh and sign-out. No password is stored by BuildWise.

## Important implementation status
This is an initial three-page build based on the supplied existing dashboard and API. Existing dashboard data sync and private file upload use the current Supabase schema. The monthly project archive scheduler, reminder delivery, verified local-download workflow, retention cleanup, restore pipeline, and full client update/message tools still need implementation before treating the storage-retention design as production-ready. No cloud files are automatically deleted by this starter.


## Simpler Supabase login (current version)

1. Open `supabase-config.js` and paste your Supabase Project URL and anon/publishable key. These are browser-safe public project settings; never put a service-role key here.
2. Keep the existing Supabase database schema and its `buildwise_auth_user_created` trigger. It creates the company, owner membership, and empty workspace when a company account is registered.
3. The login page, dashboard, and client portal use Supabase Auth directly. The protected Vercel API routes verify the Supabase Bearer access token with `@supabase/server`. The custom cookie-based login endpoints have been removed. The API remains for protected workspace and file operations only.
4. The “Keep me signed in” checkbox selects persistent storage; otherwise the session is kept only for the current browser session.
5. In Supabase Authentication URL Configuration, add your deployed Vercel URL to the allowed Site URL / Redirect URLs.

Do not expose a Supabase service-role key in any HTML or JavaScript file. The anon/publishable key is intended for browser use and relies on correctly configured Row Level Security policies.
