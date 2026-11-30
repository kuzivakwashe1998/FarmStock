# System architecture

## Current implementation

FarmStock is a modular monolith split into two npm workspaces:

- `apps/web`: React 18/Vite/TypeScript SPA, Supabase Auth browser client, TanStack Query server state, Dexie local store and an Express API adapter.
- `apps/api`: Express 5 API; request auth is verified with Supabase Auth and each request uses a Supabase client carrying the caller JWT. No service-role client is used by business routes.
- `packages/shared`: small deterministic domain calculation functions used by tests and ready to be consumed by the API/UI.
- `supabase/migrations`: schema, constraints, RLS, inventory RPC and helper functions.

The browser does not connect to a local host in production. It uses `VITE_API_URL`; Vite proxies `/api` to port 4000 in local development. Vite accepts external preview hosts for the sandbox preview. API CORS is limited by `WEB_ORIGIN`.

## Request and stock workflow

1. Supabase Auth establishes a real session.
2. Web requests attach the access token as a bearer token.
3. Express validates the token using Supabase Auth and uses a JWT-scoped PostgREST client.
4. Handler validates input with Zod and checks organisation membership/role permission.
5. RLS independently scopes reads and writes. Sensitive movement writes call `post_inventory_transaction`.
6. The database RPC re-checks `auth.uid()`, tenant membership, the corresponding inventory permission, item ownership, positive quantity, idempotency and current balance. It appends the transaction and audit entry atomically.
7. Balances are a view over posted entries; user-edited stock totals are not an independent source of truth.

## Offline path (partial)

The current client can cache inventory list records in IndexedDB and queue stock movement requests with client UUID idempotency keys. The queue survives reloads and a browser `online` event retries queued work. The server validates each operation and duplicate submissions return the original transaction identifier. A failed operation stays in the local queue and is not silently discarded.

Not yet implemented: user-facing conflict-resolution screen, on-device encryption, cached-permission refresh/expiry policy, explicit device logout queue-export UX, offline survey/task/crop/animal editing, and sync operation visibility/audit reconciliation. Retries are persisted with bounded exponential delay but no jitter. The browser does not support unrestricted offline sign-in for new accounts.

## Design principles and constraints

- One source of truth for stock is the movement ledger.
- Currency and quantities use explicit units and currency codes; financial values use database `numeric`.
- Multi-tenancy uses organisation ownership, membership permissions and RLS.
- API stays a modular monolith; no microservices or queue infrastructure without measured need.
- Supabase Storage, Realtime, Edge Functions, scheduled jobs, Twilio, payment services and weather services are not activated in the current implementation.

## Logical module dependency order

Identity and orgs → farms/locations → catalogue/suppliers → procurement receiving → ledger → farm task/crop/livestock consumption → financial/project linkage → reporting → integrations/administration. Purchase orders must not be treated as stock receipts. A verified goods receipt is the intended receiving boundary; complete PO and receipt business rules are still on the roadmap.
