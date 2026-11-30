# Security model and verification gaps

## Implemented controls

- Supabase Auth password-based authentication; no mock identity.
- Express bearer-token validation via Supabase Auth `getUser` and caller-token scoped database clients.
- Organisation membership and role-permission verification in API routes.
- PostgreSQL RLS for tenant-owned core tables and permission-specific access to financial, ledger, livestock, project and audit records.
- `SECURITY DEFINER` functions use a fixed `search_path`, reject unauthenticated calls, check organisation permission and are not executable by `public`.
- Zod request validation, JSON size limit, Helmet security headers, allowlisted CORS origin, express-rate-limit, generic error responses and no stack trace to clients.
- Stock idempotency and insufficient-balance checks performed inside a database transaction; immutable ledger trigger and audit insertion.
- Private API keys are excluded from Vite browser variables; `.env.example` contains placeholders only.

## High-priority release blockers

1. **Migration execution and RLS test:** The schema was not applied to local Supabase/Postgres in this build. Run it in a disposable database. Test every DDL statement, function grant and policy; add automated SQL policy tests. Do not infer correctness from TypeScript build.
2. **Cross-tenant mutation matrix:** Attempt reads/inserts/updates using users from two organisations and farm/project sub-scopes. Verify nested tables and relation filters do not leak. Composite FKs cover selected links, not every relation in every table.
3. **Stock reversal and adjustments:** The schema has no formal reversal source link, and movement direction for adjustments is underspecified. Do not use reversal/adjustment RPC types until lifecycle and tests are designed.
4. **Role design:** Only the owner role is provisioned automatically. Least-privilege role templates, admin role-management API/UI and farm/project-scoped permission checks are unfinished. Current organisation permission checks do not fully model individual farm/project ACLs.
5. **Secrets and operations:** Rate limiting is per process/IP and has no distributed store; add production limits, structured redacted logging, alerting, security monitoring and secret rotation.
6. **Offline data:** IndexedDB data is not encrypted at rest by this application. Define local data minimisation/expiry and permission revocation policy; test logout with pending transactions and shared devices.
7. **Storage and uploads:** No sensitive document upload workflow, private bucket policy, file size/type validation or malware scanning exists yet.
8. **Third parties:** Twilio, weather, email and payment clients/webhooks are not implemented or validated. Keep integrations disabled.
9. **Privacy/compliance:** No legal review or certification is claimed. Review Zimbabwe's data protection requirements, consent, data retention, export/deletion, breach response and cross-border hosting with qualified counsel before production.
10. **Recovery:** Backup and restoration instructions are documented but no restore drill has been executed.

## Security test checklist

- Unauthenticated `/api/*` is denied; expired/tampered JWT is denied.
- User A cannot list/query/insert/update records in organisation B by direct PostgREST or API calls.
- An active member without `finance.view` cannot query financial rows; without `inventory.view` cannot query balances/ledger; auditor has no write grants.
- User cannot forge `actor_id` for inventory transaction (RPC derives actor from `auth.uid()`).
- Wrong organisation item/farm/category/supplier composite FK is rejected.
- A repeated idempotency UUID returns one ledger row; issue above balance fails without changing balances; concurrent issues cannot overspend (the RPC uses transaction-scoped advisory locks for idempotency and item/batch/location stock keys; add an explicit concurrent-insert integration test to prove this under the deployed Postgres version).
- Direct UPDATE/DELETE to inventory history fails; audit rows cannot be edited by ordinary users.
- Invalid CORS origin, oversized body, brute force and malformed upload/webhook are rejected.
- Errors do not reveal internal SQL, keys, stack traces or personal data.

## References

Engineering references from the product brief include OWASP ASVS 5.0, OWASP Top 10, NIST SSDF, WCAG 2.2 and Zimbabwe Cyber and Data Protection Act. Mentioning references is not evidence of compliance, certification or legal advice. Evidence mapping and independent review are still needed.
