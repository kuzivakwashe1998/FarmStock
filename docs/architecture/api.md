# API contract (implemented subset)

Base URL in browser: `VITE_API_URL`, commonly `/api` behind Vite in local development. The API process mounts routes under `/api`. JSON request bodies use camelCase at the Express boundary and PostgreSQL snake_case internally. Except `/health`, every route requires a valid Supabase access token in `Authorization: Bearer …`.

## Error model

Responses use `{ "error": "stable_code" }`. Typical HTTP codes: `400` invalid input/business rejection, `401` missing/invalid session, `403` permission denied, `409` insufficient stock, `429` rate limited, `500` generic internal failure. Do not expose raw database error detail to the browser.

## Endpoint summaries

| Method + route | Query/body | Permission / behavior |
|---|---|---|
| `GET /health` | — | Liveness only; does not verify Supabase connectivity. |
| `GET /api/me` | — | Returns authenticated user id/email. |
| `GET /api/organisations` | — | Lists active memberships visible to caller. |
| `POST /api/organisations` | `{name,currency:'USD'|'ZWG'}` | Validates name; calls atomic `create_organisation` RPC; creator is Owner. |
| `GET /api/dashboard?organisationId=` | UUID | Uses tenant-filtered farm, inventory, task, animal and project rows. No hardcoded stats. |
| `GET /api/farms?organisationId=` | UUID | Lists unarchived farms. |
| `POST /api/farms` | `{organisationId,name,farmType?,district?,province?,areaHectares?}` | Requires `farms.manage`. |
| `GET /api/inventory/items?organisationId=&search=` | UUID/search | Lists first 100 active catalogue records with calculated on-hand balances. |
| `POST /api/inventory/items` | `{organisationId,name,sku?,unit,minimumStock?,reorderQuantity?,description?,categoryId?}` | Requires `inventory.create`. |
| `POST /api/inventory/transactions` | `{organisationId,itemId,batchId?,storageLocationId?,movementType,quantity,unit,idempotencyKey,reason?,reference?,unitCost?,currency?}` | Requires movement-specific permission; RPC validates tenant, stock and idempotency. Server returns a posted transaction id. |
| `GET /api/reports/stock?organisationId=` | UUID | Returns ledger-derived batch/location balances. Pagination/export not yet supported. |
| `GET /api/tasks?organisationId=` | UUID | Latest 100 task rows. |
| `POST /api/tasks` | `{organisationId,farmId,title,description?,priority?,dueAt?}` | Requires `farms.manage`; tasks are linked to a tenant farm. |
| `GET /api/livestock?organisationId=` | UUID | Latest 100 animals. |
| `POST /api/livestock` | `{organisationId,farmId,species,tagNumber?,breed?,sex?,dateOfBirth?}` | Requires `livestock.manage`. |
| `GET/POST /api/suppliers` | UUID / `{organisationId,name,contactName?,phone?,email?}` | Create requires `procurement.create`. |
| `GET/POST /api/procurement/requisitions` | UUID / `{organisationId,farmId?,currency,neededBy?,purpose}` | Create requires `procurement.create`; item/approval/quotation workflow is not yet implemented. |
| `GET/POST /api/projects` | UUID / `{organisationId,name,code?,funder?,currency,budget?,startsOn?,endsOn?}` | Create requires `projects.manage`. |
| `GET/POST /api/finance` | UUID / `{organisationId,type,category,description,amount,currency,occurredOn}` | Create requires `finance.create`; source-linked accounting/approval reports are not implemented. |

## Stock movement enums

Database enum: `opening_balance`, `receipt`, `issue`, `distribution`, `crop_application`, `feed_consumption`, `sale`, `wastage`, `return`, `adjustment`, `reversal`. Quantity must be positive. UI exposes a subset. `reversal` and `adjustment` should not be used for operational correction until source-link/approval semantics are complete. All writes require a UUID idempotency key; offline clients should retain the same key across every retry.

OpenAPI generation, pagination contracts, ETags, standardized request IDs and full endpoint-level integration tests are still pending.
