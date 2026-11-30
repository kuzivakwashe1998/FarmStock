# Manual deployment checklist

No deploy is automated by this repository.

## Staging first

- Use Node 24 LTS. Install with npm and run typecheck/test/build.
- Create a dedicated Supabase staging project; enable only needed auth methods, set email/redirect URLs and restrict allowed origins.
- Review and apply the migration to staging. Run RLS and ledger checks from `docs/testing/verification.md`. Do not use production data for tests.
- Configure email provider for verification/reset and test real message delivery.
- Deploy API to Railway (or another Node host) manually. Set Node 24, start command `npm --workspace apps/api run start` after workspace build or build the root workspace and set `npm run build`; configure `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `PORT`, `WEB_ORIGIN`. The service-role key is not needed by current HTTP request handlers.
- Deploy Vite app to Vercel manually from `apps/web` or configure the workspace root. Build command: `npm --workspace apps/web run build`; output directory: `apps/web/dist` (or provider-adjusted root output). Set `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `VITE_API_URL=https://<api-host>/api`.
- Configure Vercel SPA fallback to `index.html` and API host CORS `WEB_ORIGIN` to the exact web origin. Configure Supabase Auth redirect URLs for that origin.
- Test secure cookies/session refresh behavior, HTTPS, API rate limits, CORS, auth email delivery, org isolation, receipt/issue idempotency, insufficient stock, offline local queue and restore procedure.

## Production controls

- Keep Supabase service role and integration secrets server-only; rotate if exposed.
- Enable managed backups/PITR suitable to plan; restrict database and dashboard users.
- Run migrations as a reviewed change with backups, staging execution and a documented rollback/forward-fix plan. Never drop historical inventory or financial data.
- Configure health monitoring, error-rate alerts, log redaction, uptime checks and incident owner.
- Verify privacy notice, consent, retention, user-support and incident procedures with qualified counsel.
- Do not activate integrations until webhook/authentication/failure handling are tested.

See `.env.example`; values are placeholders only. Deployment and restoration are not verified until performed against the target accounts.
