# Permission model (current permission vocabulary)

Permissions are capability codes attached to organisation-scoped roles. An active user must have an `organisation_members` row and a role permission. API handlers and RLS both enforce selected permissions. The only initial role created automatically is `Owner`, which receives all codes present at organisation creation time. Custom role editing, invitation acceptance and permission administration are not exposed in the current UI.

| Capability | Intended operation | Current enforcement/use |
|---|---|---|
| `organisation.manage` | Membership/settings | Org update RLS; role and invitation administration pending |
| `farms.view` | Farm read | Defined; farm reads currently require membership |
| `farms.manage` | Farm/field/task write | Farm/task creation and RLS |
| `inventory.view` | Catalogue/ledger read | Inventory item and ledger reads |
| `inventory.create` | Catalogue item | API + RLS |
| `inventory.receive` | Receipt/opening/return | API + ledger RPC |
| `inventory.issue` | Issue/consumption/distribution | API + ledger RPC |
| `inventory.adjust` | Approved adjustment/reversal | RPC permission only; correction workflows are unfinished |
| `procurement.create` | Supplier/requisition creation | API + RLS |
| `procurement.approve` | Approve requisition/order | RLS foundation; approval API/UI absent |
| `livestock.view/manage` | Animal and livestock records | Read/write policies; animal create route |
| `finance.view/create/approve` | Financial data and workflow | Read/write policies and simple create route; approval absent |
| `projects.view/manage` | Projects/farmer registry | Policies and project create route |
| `distributions.create/acknowledge` | Issue/recipient confirmation | Read/RPC permission vocabulary; complete distribution workflow absent |
| `reports.export` | Export data | Reserved; export routes absent |
| `audit.view` | Audit inspection | Audit read RLS; full audit UI/export absent |

The current policy model is organisation-wide for most records. The requested fine-grained farm and project site authorisation is not complete. Production roles should be least-privilege and validated against the full access-control matrix before use.
