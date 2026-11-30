# FarmStock ZW

**Agricultural operations and inventory accountability for Zimbabwe.** This repository is an actively developed, production-oriented foundation—not a claim that every feature in the long-range product brief is complete. It contains a working React application, an authenticated Express API, Supabase migrations with organisation-scoped RLS, an append-only inventory movement workflow, initial farm and operational registers, and a persistent local queue for offline stock movements. Remaining scope is listed explicitly below.

## What is implemented today

- React 18, Vite, TypeScript, Tailwind, responsive desktop/mobile layouts and an installable-web-app manifest.
- Supabase Auth sign-in, account registration and password recovery. Authentication is real; there is no mock account or seeded demo data.
- Atomic organisation creation with an owner role and permission assignment.
- Supabase PostgreSQL schema and RLS foundations for organisations, farms, fields, storage locations, inventory, procurement requisitions and receipts, livestock, projects, distributions, tasks, finance, audit and sync operations.
- Express API with bearer-token verification, request validation, rate limiting, security headers, organisation/permission checks and sanitized errors.
- Inventory catalogue, receipts/issues/wastage/distribution movement posting, ledger-derived stock balance, idempotency and a database-enforced insufficient-stock check. Ledger rows are append-only; there is no direct update/delete API.
- Farm registration; task, supplier, requisition, livestock, project and financial transaction registers with initial create/list paths.
- A real dashboard derived from organisation records, not placeholder production KPIs.
- Dexie/IndexedDB cache and a durable offline queue for inventory movements. Reconnection triggers sync; server idempotency prevents a repeated client operation from being booked twice.
- Six shared business-rule tests and three API validation/permission tests.

This is **not yet the complete feature set in the requested master brief**. For example, full PO/quotation/receiving approval workflows, livestock event/reconciliation UI, crop applications and harvests, distribution acknowledgement workflow, survey builder, equipment, budgets, import/export, weather, WhatsApp, subscription/payment processing, complete report exports, broader offline module coverage, conflict resolution UI and platform administration remain incomplete or not configured. See `docs/implementation-status.md`.

## Architecture

```text
apps/web       React SPA / Vite / Supabase Auth / TanStack Query / Dexie
apps/api       Express modular monolith / Zod validation / user-scoped Supabase client
packages/shared  deterministic shared domain calculations and types
supabase       PostgreSQL schema migrations, RLS policies and transaction RPCs
docs           architecture, schema, security, deployment, status and testing
```

The browser only receives the Supabase project URL and public anon key. The API creates a Supabase client scoped to the request's bearer JWT; the service-role credential is not used by this implementation. Critical stock writes use a narrowly scoped, permission-checking Postgres RPC. Read and write RLS is a second boundary, not a substitute for API checks. See `docs/architecture/system.md` and `docs/security/security-model.md`.

## Requirements

- Node.js **24 LTS** (the current sandbox used Node 22 for verification; npm reported the expected engine warning. The project targets Node 24 and must be verified again on Node 24 before production use).
- npm 10+.
- A Supabase project for hosted development, or the Supabase CLI and Docker for local Supabase.

## Local setup

1. Install Node 24 (for example, with `nvm install 24 && nvm use 24`).
2. Install dependencies: `npm install`.
3. Create a Supabase project and copy the project URL and public anon/publishable key. Never put the service-role secret in the browser.
4. Copy `.env.example` to `.env`. Set `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `PORT`, and `WEB_ORIGIN`. The `VITE_` variables are public; backend values are server-only. `SUPABASE_SERVICE_ROLE_KEY` is listed only to make its server-only handling explicit and is not required by current routes.
5. Apply `supabase/migrations/202611300001_initial_schema.sql` using the Supabase SQL Editor or the CLI. For the CLI, link the project and run `supabase db push` after installing the CLI and reviewing the migration. The migration has **not** been applied against a live project as part of this repository build.
6. In Supabase Authentication settings, configure allowed redirect URLs for local and production hosts and select email verification/password policies appropriate to the organisation. Configure an email provider before relying on verification or recovery delivery.
7. Start the web and API processes together: `npm run dev`. The browser is served at `http://localhost:5173`; the API listens on port 4000. If the API cannot connect, check the API-side Supabase variables and `WEB_ORIGIN`.
8. Register with email/password and verify email if enabled. Create an organisation. The creating user is provisioned an Owner role. Add farms/items and test stock posting with a receipt before issuing stock.

With Supabase variables absent, the frontend intentionally shows an environment setup screen. It does not pretend that authentication or database calls work.

## Commands

```sh
npm run dev          # frontend + API
npm run dev:web      # frontend only (API proxy assumes localhost:4000)
npm run dev:api      # API only (requires backend .env)
npm run typecheck
npm test
npm run build
npm audit            # includes development dependencies
npm audit --omit=dev # runtime dependency audit
```

`npm run build` compiles both workspaces. For local offline Supabase, see the official Supabase CLI documentation, install the CLI separately, then use `supabase start`, `supabase db reset`, and `supabase test db` where configured. The schema has not yet been validated by a local Postgres/Supabase integration test in this delivery.

## Environment variables

See `.env.example`. No real credentials belong in Git. `SUPABASE_SERVICE_ROLE_KEY`, if added to future server-side jobs, must remain server-side and should be removed from the environment when unused. Never add a `VITE_` prefix to private API credentials.

## Security and data integrity

- User access is authenticated through Supabase Auth; each request passes its bearer token to a user-scoped Supabase client.
- Organisation membership and `role_permissions` are checked in API handlers and RLS policies.
- Stock posting happens through `post_inventory_transaction`, which checks membership and the relevant receipt/issue/adjust permission, applies idempotency, checks available quantity and records an audit row in one database transaction.
- Posted stock movement rows reject UPDATE and DELETE. Corrections must be new traceable entries; full reversal linkage and the approval workflow remain follow-up work.
- Monetary amounts use PostgreSQL `numeric`, never JS floating point for ledger storage. The current finance UI stores original amount and currency. Automated exchange-rate sourcing and accounting compliance are not implemented.
- Sensitive file storage buckets, malware scanning, MFA policy, formal penetration testing and independently verified backup restoration are not yet configured.

Do not use production farmer, beneficiary, financial or location data until the security gaps and migration tests in `docs/security/security-model.md` are closed.

## API (implemented routes)

All `/api/*` routes except `/health` require `Authorization: Bearer <Supabase access token>`.

| Method | Path | Purpose |
|---|---|---|
| GET | `/health` | API liveness only |
| GET | `/api/me` | Authenticated profile identity |
| GET/POST | `/api/organisations` | Current memberships / atomic initial organisation setup |
| GET | `/api/dashboard?organisationId=…` | Real organisation-level summary |
| GET/POST | `/api/farms` | Farm register |
| GET/POST | `/api/inventory/items` | Inventory catalogue; optional `search` on GET |
| POST | `/api/inventory/transactions` | Idempotent ledger movement RPC |
| GET | `/api/reports/stock` | Current inventory balance rows |
| GET/POST | `/api/tasks` | Farm task register / initial task creation |
| GET/POST | `/api/livestock` | Animal register / initial animal creation |
| GET/POST | `/api/suppliers` | Supplier directory |
| GET/POST | `/api/procurement/requisitions` | Requisition header records |
| GET/POST | `/api/projects` | Project register |
| GET/POST | `/api/finance` | Income/expense tracking records |

This is an initial API surface, not the full requested OpenAPI contract. Error responses use stable short `error` codes; internal stack traces are not returned.

## Tests and verification

See `docs/testing/verification.md`. Current automated tests cover deterministic calculations, API input validation and movement-to-permission mapping. They do **not** cover a real Supabase instance, RLS attack cases, end-to-end workflows, Workbox/service-worker behavior, multi-device sync conflicts, deployment hosting or recovery. Do not treat the passing build as proof of production readiness.

## Manual deployment (no deployment is performed by this repository)

1. Create/prepare a production Supabase project. Review the migration, apply it to a staging database first, and run the required SQL/RLS tests before production.
2. Configure Supabase Auth redirect URLs, email delivery and allowed origins. Configure backups and run a restore rehearsal.
3. Deploy the API manually to Railway or another Node 24 host: set `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `PORT`, and `WEB_ORIGIN` for the exact production frontend origin. Use TLS, health checks, log redaction and rate monitoring. Do not set a browser-exposed secret.
4. Deploy `apps/web` manually to Vercel as a Vite application. Set `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, and `VITE_API_URL` to the deployed API's HTTPS `/api` base. Ensure SPA fallback is enabled.
5. Configure permitted CORS origin and authentication redirect URLs; deploy a release candidate; test sign-in, org isolation, stock receipt/issue, ledger idempotency and offline recovery against staging.
6. Enable external integrations only after credentials, webhook signature verification, retries, monitoring and failure tests are in place.

See `docs/deployment/manual-deployment.md` and `docs/deployment/backup-recovery.md`. There is no CI/CD workflow or automatic deployment in this repository.

## Roadmap status

The master prompt describes a broad enterprise platform. This repository establishes its core foundation and connects several initial records and flows, but it does not satisfy the complete product Definition of Done yet. The honest implementation inventory and prioritized remaining work is maintained in `docs/implementation-status.md`.
