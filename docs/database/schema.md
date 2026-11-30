# Database schema reference (current migration)

Migration: `supabase/migrations/202611300001_initial_schema.sql`. Apply to a disposable Supabase project first; migration execution has not been tested against a live database in this delivery.

## Entity relationship overview

```mermaid
erDiagram
  AUTH_USERS ||--|| PROFILES : profile
  AUTH_USERS ||--o{ ORGANISATION_MEMBERS : belongs
  ORGANISATIONS ||--o{ ORGANISATION_MEMBERS : contains
  ROLES ||--o{ ORGANISATION_MEMBERS : assigned
  ROLES ||--o{ ROLE_PERMISSIONS : grants
  ORGANISATIONS ||--o{ FARMS : owns
  FARMS ||--o{ FIELDS : contains
  FARMS ||--o{ STORAGE_LOCATIONS : contains
  ORGANISATIONS ||--o{ SUPPLIERS : registers
  ORGANISATIONS ||--o{ INVENTORY_ITEMS : owns
  INVENTORY_ITEMS ||--o{ INVENTORY_BATCHES : batch
  INVENTORY_ITEMS ||--o{ INVENTORY_TRANSACTIONS : ledger
  INVENTORY_BATCHES ||--o{ INVENTORY_TRANSACTIONS : trace
  STORAGE_LOCATIONS ||--o{ INVENTORY_TRANSACTIONS : location
  SUPPLIERS ||--o{ PURCHASE_ORDERS : fulfils
  PURCHASE_ORDERS ||--o{ GOODS_RECEIPTS : received
  ORGANISATIONS ||--o{ LIVESTOCK_ANIMALS : owns
  FARMS ||--o{ LIVESTOCK_ANIMALS : manages
  ORGANISATIONS ||--o{ PROJECTS : owns
  PROJECTS ||--o{ PROJECT_SITES : includes
  PROJECTS ||--o{ DISTRIBUTIONS : funds
  INVENTORY_TRANSACTIONS ||--o{ DISTRIBUTIONS : issued_as
  ORGANISATIONS ||--o{ FINANCIAL_TRANSACTIONS : records
  ORGANISATIONS ||--o{ AUDIT_LOGS : audits
```

## Table reference

| Domain | Tables | Notes |
|---|---|---|
| Identity | `profiles`, `organisations`, `organisation_members`, `roles`, `permissions`, `role_permissions`, `invitations` | Organisation bootstrap RPC creates owner role/membership. Invitation lifecycle UI and accepted-invite RPC are pending. |
| Farm | `farms`, `farm_members`, `fields`, `production_seasons`, `storage_locations` | Farm and field identifiers are tenant-scoped; GPS/area are optional. |
| Inventory | `inventory_categories`, `inventory_items`, `inventory_batches`, `inventory_transactions`, `inventory_balances` view, `stock_counts`, `stock_count_items` | Transaction history has append-only trigger; inventory balance view is derived. Reservations and unusable/quarantine balance accounting are not yet complete. |
| Procurement | `suppliers`, `purchase_requisitions`, `requisition_items`, `purchase_orders`, `purchase_order_items`, `goods_receipts`, `goods_receipt_items` | Schema supports more than the implemented requisition-header API. Receipt-to-ledger orchestration is pending. |
| Livestock | `livestock_groups`, `livestock_animals`, `livestock_events` | Individual animal register is exposed; reconciliation and event forms/reports remain pending. |
| Project | `projects`, `project_sites`, `farmer_profiles`, `distributions` | Initial project CRUD is exposed. Survey, visit, training and acknowledgement subdomains are pending. |
| Operations/finance | `farm_tasks`, `financial_transactions` | Initial create/list APIs exist. Approval, budgets, payments, attachments and exchange-rate sourcing are not implemented. |
| Platform | `audit_logs`, `sync_operations`, `notifications` | Audit rows are written by stock RPC. Full notification delivery, administration and sync-history UI remain pending. |

## Important constraints and indexes

- UUID primary keys by default; tenant and relationship indexes/unique keys support composite same-organisation foreign keys.
- Money uses `numeric(18,2)` or `numeric(18,4)` plus an explicit `USD` or `ZWG` currency enum. Quantities use `numeric(16,3)` plus explicit unit text.
- `organisation_id` is explicit on tenant-owned business entities. Composite foreign keys prevent common cross-organisation farm/item/project substitution.
- Inventory operation unique constraint: `(organisation_id, idempotency_key)`.
- Item SKU unique per organisation; batch code unique per organisation/item; requisition/order references unique per tenant.
- Important indexes cover organisation, item/batch/location, expiry, farm/status, project status and audit time.
- Soft archive fields are limited to master records where a historical reference should remain.

## Ledger semantics and known limits

`post_inventory_transaction` accepts strictly positive quantities and movement types. Receipts/opening balance/returns increase the current balance; issue/distribution/crop/feed/sale/wastage movements decrease it. The current reversal type is treated as an increase and does not yet require a `reverses_transaction_id`; do not use it as a general correction until reversal linkage is implemented. Adjustment direction is also not yet a signed/reconciliation workflow. The API/UI currently exposes receipt, issue, distribution and wastage. Batch/expiry/FEFO and storage allocations are in the schema but not fully enforced in receiving/issuing UX.

## RLS overview

Policies use helper functions `is_org_member(uuid)` and `has_org_permission(uuid,text)` that resolve membership from the authenticated JWT subject. Tenant reads are scoped by membership; selected sensitive domains (finance, inventory ledger, livestock, projects, audit) have permission-specific read policies. Writes are intentionally narrower than reads and depend on capability. Stock posting and org bootstrap are `SECURITY DEFINER` functions with explicit auth/permission checks and fixed search paths. RLS tests are still required before production.

## Apply and verify

1. Set up a non-production Supabase project.
2. Review migration SQL.
3. Run migration through SQL Editor or Supabase CLI.
4. Check all tables, indexes, constraints, triggers, function grants, RLS enabled flags and policies in Dashboard.
5. Run direct anonymous, cross-tenant and wrong-permission checks described in `docs/security/security-model.md`.
6. Do not seed real farm or beneficiary data before these tests pass.

No production seed dataset is included. A disposable sample-data seed should be created later with fabricated records only.
