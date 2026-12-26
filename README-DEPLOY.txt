BUILDWISE AI — REDEPLOY PACKAGE

FILES
- index.html: company sign-in / registration page (startup loader now has a timeout and reports errors).
- index3.html: main construction dashboard.
- api/index.js: authenticated Vercel API.
- supabase/schema.sql: database schema and policies.
- supabase-config.js: browser Supabase settings template — fill in the Project URL and publishable/anon key.
- vercel.json: API rewrite to api/index.js.
- index2-legacy-client-portal.html: retained old portal page, NOT wired to this API version; do not rename/deploy as index2.html until its auth flow is updated.

IMPORTANT BEFORE DEPLOYING
1. Back up your current GitHub repository and do not delete your existing Supabase project or database.
2. Fill in supabase-config.js with your Supabase Project URL and publishable/anon key. Never put the service-role key here.
3. In Vercel → Project → Settings → Environment Variables, set:
   SUPABASE_URL = your Supabase Project URL
   SUPABASE_PUBLISHABLE_KEY = your Supabase publishable key (or use SUPABASE_ANON_KEY)
   SUPABASE_STORAGE_BUCKET = buildwise-private
   Optional MailerSend: MAILERSEND_API_KEY, MAILERSEND_FROM_EMAIL, MAILERSEND_FROM_NAME
4. Ensure the SQL in supabase/schema.sql has already been run on the Supabase project. Do not rerun blindly on a database with existing data.
5. Push this package's files to the SAME GitHub repository connected to your Vercel project, keeping the directory structure exactly as shown.
6. Vercel Build Settings: Framework Preset = Other; Build Command = empty; Output Directory = .; Install Command = npm install.
7. Redeploy and check https://YOUR-DOMAIN/api/health. It should return {"ok":true,"service":"BuildWise API"}.
8. Then open /index.html in a private/incognito window.

NOTES
- The current API validates Supabase bearer tokens using @supabase/server. The dashboard attaches the active Supabase access token to /api requests.
- This package intentionally does not contain any Supabase credentials or MailerSend secrets.
- The client portal page is preserved as a legacy file only; it currently calls cookie-auth endpoints that are not present in this API version.
- Keep backups of existing workspace data before changing deployments.
