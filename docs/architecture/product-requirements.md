# Product requirements and scope map

## Users and primary journeys

- **Farm owner/manager:** create workspace and farms, register stock, issue stock to farm use, manage tasks and monitor low stock.
- **Inventory officer:** maintain catalogue, receive/issue stock, inspect ledger and act on reorder thresholds.
- **Procurement officer:** register suppliers and create needs/requisition headers before ordering.
- **Livestock manager:** register animals to a farm and retain a tenant-scoped animal record.
- **Finance/project user:** record a currency-tagged income/expense or project record.
- **Auditor:** later read-only access to traceable source records and exports; role/UI not yet provisioned.

## Implemented vertical journeys

1. Register a user via Supabase Auth → verify email if enabled → create organisation → owner role/membership.
2. Register farm → add inventory item → post receipt/opening stock → issue stock → see calculated on-hand and recent ledger activity.
3. Go offline after loading inventory → save supported movement to IndexedDB with stable client UUID → reconnect → API validates and posts once or retains failure for retry.
4. Add task, animal, supplier, procurement requisition header, project or financial transaction through server-validated create form and list view.

## Product principles

- Zimbabwe-first USD/ZWG display and configurable units; no assumed exchange rate.
- Offline work is explicit: server-authoritative actions can fail on reconnect and must not be falsely confirmed as posted.
- Physical stock changes only through ledger movement, not a form field that overwrites current balance.
- Stock order is not stock receipt. A verified receipt-to-stock workflow is a required future acceptance gate.
- Recipient acknowledgement is independent of issuing inventory.
- Every aggregate must have documented definition, filters and source records before it is labelled a KPI.

## Module dependency / acceptance map

| Module | Current data/API/UI | Required next acceptance gate |
|---|---|---|
| Identity + tenant | Auth, profiles, org/member/role/permission tables, bootstrap | RLS attack matrix, member invitations, role management, org/farm/project boundaries |
| Farm/field | Farm create/list; fields/seasons schema | Fields/paddocks, map optionality, membership, historical seasons and tests |
| Inventory | Catalogue and append-only core movement flow | batch/location allocation, count approvals, adjustments/reversals, reservations, expiry and concurrency tests |
| Procurement | Supplier directory, requisition header, PO/receipt schema | quotations/approval and partial receipt atomic posting to ledger |
| Crop | no workflows | season planning, activities, application↔ledger linkage, harvest/yield/cost history |
| Livestock | animal register, schema for groups/events | events/health/feed/breeding, deterministic reconciliation, audit tests |
| Finance | basic currency-tagged income/expense form | source links, approvals, budgets, payment state, exports and reconciled economics |
| NGO/project | project register and core schema | farmer consent, site, survey, visit/training, distribution acknowledgement and report audit |
| Offline/PWA | shell precache, Dexie cache and stock outbox | wider module coverage, queue resolution UX, cache security, device/conflict/browser tests |
| Reporting | live dashboard + stock balance endpoint | central filters, definitions, pagination/export and reconciliation checks |
| Integrations/admin | env placeholders only | verified providers, signed webhooks, retries, roles, settings and support monitoring |

No module listed as incomplete should be represented to customers as complete.
