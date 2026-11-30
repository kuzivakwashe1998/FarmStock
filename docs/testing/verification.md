# Test and verification guide

## Automated checks

```sh
npm run typecheck
npm test
npm run build
npm audit
npm audit --omit=dev
```

Tests currently cover deterministic inventory balance/discrepancy/livestock arithmetic and inventory request shape/permission mapping. They do not use a running Supabase instance.

## Database tests to add/run before pilot

1. Apply migration to a fresh disposable Supabase project/local stack.
2. Create two users and two organisations; bootstrap owner memberships using Auth JWTs.
3. Create member roles with limited permissions and test read/write policies through authenticated PostgREST, not just `service_role`.
4. Verify composite tenant foreign keys reject cross-org records and nullable references behave as expected.
5. Post receipt/issue/repeated UUID/concurrent issues; verify exactly one idempotent row and no negative stock. Test rollback when audit insert or downstream constraint fails.
6. Verify movement history and audit table are immutable for normal users; confirm RLS state and function grants.

## Browser test cases still required

- Registration, verification, sign-in, recovery, organisation bootstrap, session refresh/logout.
- CRUD forms/list filters/validation/loading/empty/error states against staging.
- Mobile layout, keyboard-only navigation, focus visibility, contrast and screen reader names.
- Offline cache available after reload, offline movement queue persists, reconnect synchronises once, permission change and expired session fail visibly, logout does not silently delete queued data.
- Rejected offline transaction recovery, network interruption mid-request and two-device issue race.

## Report reconciliation

For every report, compare aggregate totals to source rows for identical tenant, filters, date range, currency and unit. Specifically verify that opening/reversal movements and zero-stock cases are handled without double counting. Current dashboard is limited and is not an audited report engine.
