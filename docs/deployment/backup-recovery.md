# Backup and recovery runbook (procedure to validate)

This is a procedure outline, not evidence that backups are configured or a restore has passed.

1. Select a Supabase plan and backup/PITR retention that meets the organisation's recovery objectives and data obligations. Document RPO/RTO, approver, incident contact and retention.
2. Enable project backups/PITR in the Supabase Dashboard if available for the plan. Securely store periodic logical exports outside the application repository; restrict access and encrypt at rest.
3. Ensure private file buckets (when introduced) are backed up independently with object metadata and access policies. Current implementation has no document bucket workflow.
4. Before a schema migration, capture a restorable backup and record migration version. Apply to staging first.
5. Quarterly, restore to an isolated recovery project. Validate auth references, row counts, tenant relationships, inventory ledger balances against recomputed transactions, finance amounts/currencies, storage objects and RLS policies. Record elapsed time and findings.
6. During incident recovery, restrict writes if necessary, preserve logs, identify recovery point, restore into a controlled project, verify migration version/permissions and only then switch configured endpoints manually.
7. Pending IndexedDB writes are device-local and are not included in server database backups. Current client queue has no export/recovery workflow; include device recovery limitations in incident communications.

A successful backup job is not a successful recovery test. No recovery rehearsal has been run for this project.
