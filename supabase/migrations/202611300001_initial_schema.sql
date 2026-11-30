-- FarmStock ZW foundational multi-tenant schema. Apply with `supabase db push`.
create extension if not exists pgcrypto;
create type public.currency_code as enum ('USD','ZWG');
create type public.inventory_movement_type as enum ('opening_balance','receipt','issue','distribution','crop_application','feed_consumption','sale','wastage','return','adjustment','reversal');
create type public.procurement_status as enum ('draft','submitted','approved','rejected','ordered','partially_received','received','cancelled');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '', phone text, preferred_language text not null default 'en',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.organisations (
  id uuid primary key default gen_random_uuid(), name text not null, country_code char(2) not null default 'ZW',
  default_currency public.currency_code not null default 'USD', timezone text not null default 'Africa/Harare',
  created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), archived_at timestamptz
);
create table public.roles (
  id uuid primary key default gen_random_uuid(), organisation_id uuid references public.organisations(id) on delete cascade,
  name text not null, is_system boolean not null default false, unique(organisation_id,name)
);
create table public.permissions (code text primary key, description text not null);
create table public.role_permissions (
  role_id uuid not null references public.roles(id) on delete cascade, permission_code text not null references public.permissions(code) on delete cascade,
  primary key(role_id,permission_code)
);
create table public.organisation_members (
  organisation_id uuid not null references public.organisations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role_id uuid not null references public.roles(id), status text not null default 'active' check(status in ('invited','active','suspended')),
  created_at timestamptz not null default now(), primary key(organisation_id,user_id)
);
create table public.invitations (
  id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id) on delete cascade,
  email text not null, role_id uuid not null references public.roles(id), invited_by uuid not null references public.profiles(id),
  token_hash text not null unique, expires_at timestamptz not null, accepted_at timestamptz, created_at timestamptz not null default now()
);
create table public.farms (
  id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), name text not null,
  farm_type text, district text, province text, latitude numeric(9,6), longitude numeric(9,6), area_hectares numeric(12,3) check(area_hectares is null or area_hectares>=0),
  created_at timestamptz not null default now(), archived_at timestamptz, unique(organisation_id,name)
);
create table public.farm_members (
  farm_id uuid not null references public.farms(id) on delete cascade, user_id uuid not null references public.profiles(id), role text not null default 'member',
  primary key(farm_id,user_id)
);
create table public.fields (
  id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), farm_id uuid not null references public.farms(id),
  name text not null, area_hectares numeric(12,3) check(area_hectares is null or area_hectares>=0), soil_type text, irrigation text, boundary_geojson jsonb,
  created_at timestamptz not null default now(), archived_at timestamptz
);
create table public.production_seasons (
  id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), farm_id uuid not null references public.farms(id),
  name text not null, starts_on date, ends_on date, status text not null default 'planned' check(status in ('planned','active','completed','cancelled')),
  created_at timestamptz not null default now(), check(ends_on is null or starts_on is null or ends_on>=starts_on)
);
create table public.storage_locations (
  id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), farm_id uuid references public.farms(id),
  name text not null, location_type text not null default 'store', description text, created_at timestamptz not null default now()
);
create table public.inventory_categories (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), name text not null, unique(organisation_id,name)
);
create table public.suppliers (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), name text not null, contact_name text,
 phone text, email text, address text, verification_status text not null default 'unverified' check(verification_status in ('unverified','pending','verified','rejected')),
 created_at timestamptz not null default now(), archived_at timestamptz
);
create table public.inventory_items (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), category_id uuid references public.inventory_categories(id),
 name text not null, sku text, unit text not null, minimum_stock numeric(16,3) not null default 0 check(minimum_stock>=0), reorder_quantity numeric(16,3) not null default 0 check(reorder_quantity>=0),
 purchase_price numeric(18,4), purchase_currency public.currency_code, supplier_id uuid references public.suppliers(id), description text,
 created_at timestamptz not null default now(), archived_at timestamptz, unique(organisation_id,sku), check(purchase_price is null or purchase_price>=0)
);
create table public.inventory_batches (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), item_id uuid not null references public.inventory_items(id),
 batch_code text not null, supplier_id uuid references public.suppliers(id), received_at timestamptz, expires_on date, unit_cost numeric(18,4), currency public.currency_code,
 status text not null default 'usable' check(status in ('usable','quarantined','damaged','expired')), created_at timestamptz not null default now(), unique(organisation_id,item_id,batch_code)
);
create table public.inventory_transactions (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), item_id uuid not null references public.inventory_items(id),
 batch_id uuid references public.inventory_batches(id), storage_location_id uuid references public.storage_locations(id), movement_type public.inventory_movement_type not null,
 quantity numeric(16,3) not null check(quantity>0), unit text not null, unit_cost numeric(18,4), currency public.currency_code,
 reference text, reason text, related_record_id uuid, idempotency_key uuid not null, actor_id uuid not null references public.profiles(id),
 occurred_at timestamptz not null default now(), created_at timestamptz not null default now(), unique(organisation_id,idempotency_key)
);
create table public.stock_counts (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), storage_location_id uuid references public.storage_locations(id),
 status text not null default 'draft' check(status in ('draft','submitted','approved','rejected')), counted_by uuid references public.profiles(id), counted_at timestamptz,
 approved_by uuid references public.profiles(id), created_at timestamptz not null default now()
);
create table public.stock_count_items (
 id uuid primary key default gen_random_uuid(), stock_count_id uuid not null references public.stock_counts(id) on delete cascade,
 item_id uuid not null references public.inventory_items(id), batch_id uuid references public.inventory_batches(id), expected_quantity numeric(16,3) not null,
 counted_quantity numeric(16,3) not null check(counted_quantity>=0), unique(stock_count_id,item_id,batch_id)
);
create table public.purchase_requisitions (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), farm_id uuid references public.farms(id), requested_by uuid not null references public.profiles(id),
 status public.procurement_status not null default 'draft', currency public.currency_code not null, needed_by date, purpose text, created_at timestamptz not null default now(), submitted_at timestamptz, approved_by uuid references public.profiles(id)
);
create table public.requisition_items (
 id uuid primary key default gen_random_uuid(), requisition_id uuid not null references public.purchase_requisitions(id) on delete cascade,
 item_id uuid references public.inventory_items(id), description text not null, quantity numeric(16,3) not null check(quantity>0), unit text not null, estimated_unit_price numeric(18,4)
);
create table public.purchase_orders (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), supplier_id uuid not null references public.suppliers(id), requisition_id uuid references public.purchase_requisitions(id),
 order_number text not null, status public.procurement_status not null default 'approved', currency public.currency_code not null, ordered_at timestamptz not null default now(), expected_at date,
 created_by uuid not null references public.profiles(id), created_at timestamptz not null default now(), unique(organisation_id,order_number)
);
create table public.purchase_order_items (
 id uuid primary key default gen_random_uuid(), purchase_order_id uuid not null references public.purchase_orders(id) on delete cascade, item_id uuid references public.inventory_items(id),
 description text not null, quantity_ordered numeric(16,3) not null check(quantity_ordered>0), quantity_received numeric(16,3) not null default 0 check(quantity_received>=0 and quantity_received<=quantity_ordered),
 unit text not null, unit_price numeric(18,4) not null check(unit_price>=0)
);
create table public.goods_receipts (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), purchase_order_id uuid not null references public.purchase_orders(id),
 received_by uuid not null references public.profiles(id), reference text, status text not null default 'verified' check(status in ('draft','verified','rejected')),
 received_at timestamptz not null default now(), created_at timestamptz not null default now()
);
create table public.goods_receipt_items (
 id uuid primary key default gen_random_uuid(), goods_receipt_id uuid not null references public.goods_receipts(id) on delete cascade,
 purchase_order_item_id uuid not null references public.purchase_order_items(id), item_id uuid not null references public.inventory_items(id), batch_id uuid references public.inventory_batches(id),
 storage_location_id uuid references public.storage_locations(id), quantity_accepted numeric(16,3) not null default 0 check(quantity_accepted>=0), quantity_rejected numeric(16,3) not null default 0 check(quantity_rejected>=0),
 rejection_reason text
);
create table public.livestock_groups (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), farm_id uuid not null references public.farms(id), name text not null, species text not null, location text, created_at timestamptz not null default now()
);
create table public.livestock_animals (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), farm_id uuid not null references public.farms(id), group_id uuid references public.livestock_groups(id),
 tag_number text, species text not null, breed text, sex text, date_of_birth date, acquired_on date, acquisition_cost numeric(18,4), currency public.currency_code,
 status text not null default 'active' check(status in ('active','sold','deceased','missing')), created_at timestamptz not null default now(), unique(organisation_id,tag_number)
);
create table public.livestock_events (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), farm_id uuid not null references public.farms(id), animal_id uuid references public.livestock_animals(id),
 group_id uuid references public.livestock_groups(id), event_type text not null check(event_type in ('purchase','birth','sale','death','movement','treatment','vaccination','weight','feed','production','reconciliation')),
 quantity integer not null default 1 check(quantity>0), occurred_on date not null default current_date, notes text, recorded_by uuid not null references public.profiles(id), created_at timestamptz not null default now()
);
create table public.projects (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), name text not null, code text, funder text, starts_on date, ends_on date,
 budget numeric(18,2), currency public.currency_code, status text not null default 'active' check(status in ('planned','active','completed','cancelled')), created_at timestamptz not null default now()
);
create table public.project_sites (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), project_id uuid not null references public.projects(id), name text not null,
 district text, province text, latitude numeric(9,6), longitude numeric(9,6), status text not null default 'active', created_at timestamptz not null default now()
);
create table public.farmer_profiles (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), full_name text not null, phone text, district text, province text,
 consent_recorded_at timestamptz, verification_status text not null default 'pending' check(verification_status in ('pending','verified','rejected')), created_at timestamptz not null default now()
);
create table public.distributions (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), project_id uuid not null references public.projects(id), project_site_id uuid references public.project_sites(id),
 farmer_id uuid references public.farmer_profiles(id), inventory_transaction_id uuid not null references public.inventory_transactions(id), reference text not null, purpose text,
 status text not null default 'issued' check(status in ('recorded','issued','acknowledged','disputed','needs_review')), acknowledged_quantity numeric(16,3), acknowledged_at timestamptz,
 recorded_by uuid not null references public.profiles(id), created_at timestamptz not null default now(), unique(organisation_id,reference)
);
create table public.farm_tasks (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), farm_id uuid not null references public.farms(id), field_id uuid references public.fields(id), project_id uuid references public.projects(id),
 title text not null, description text, status text not null default 'pending' check(status in ('pending','assigned','in_progress','completed','cancelled','needs_review')),
 priority text not null default 'normal' check(priority in ('low','normal','high','urgent')), due_at timestamptz, assigned_to uuid references public.profiles(id), completed_at timestamptz,
 created_by uuid not null references public.profiles(id), created_at timestamptz not null default now()
);
create table public.financial_transactions (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), farm_id uuid references public.farms(id), project_id uuid references public.projects(id),
 transaction_type text not null check(transaction_type in ('income','expense')), category text not null, description text not null, amount numeric(18,2) not null check(amount>=0), currency public.currency_code not null,
 exchange_rate numeric(18,8), exchange_rate_source text, converted_amount numeric(18,2), occurred_on date not null, reference text, created_by uuid not null references public.profiles(id), created_at timestamptz not null default now()
);
create table public.audit_logs (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), actor_id uuid references public.profiles(id), action text not null,
 entity_type text not null, entity_id uuid, reason text, before_data jsonb, after_data jsonb, request_id uuid, created_at timestamptz not null default now()
);
create table public.sync_operations (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), actor_id uuid not null references public.profiles(id), client_operation_id uuid not null,
 entity_type text not null, status text not null default 'queued' check(status in ('queued','succeeded','conflict','failed')), error_code text, created_at timestamptz not null default now(), resolved_at timestamptz,
 unique(organisation_id,client_operation_id)
);
create table public.notifications (
 id uuid primary key default gen_random_uuid(), organisation_id uuid not null references public.organisations(id), user_id uuid not null references public.profiles(id), title text not null, body text not null,
 read_at timestamptz, created_at timestamptz not null default now()
);

insert into public.permissions(code,description) values
 ('organisation.manage','Manage organisation members and settings'),('farms.view','View farms and operations'),('farms.manage','Manage farms and fields'),
 ('inventory.view','View inventory'),('inventory.create','Create catalogue items'),('inventory.issue','Issue inventory'),('inventory.receive','Receive inventory'),('inventory.adjust','Create approved stock adjustments'),
 ('procurement.create','Create procurement records'),('procurement.approve','Approve procurement'),('livestock.manage','Manage livestock records'),('finance.view','View financial records'),('finance.create','Create financial records'),
 ('projects.manage','Manage projects'),('distributions.create','Record distributions'),('distributions.acknowledge','Acknowledge or dispute distributions'),('reports.export','Export reports'),('audit.view','View audit records');

create index farms_org_idx on public.farms(organisation_id);
create index fields_farm_idx on public.fields(farm_id);
create index transactions_org_time_idx on public.inventory_transactions(organisation_id,occurred_at desc);
create index transactions_item_batch_idx on public.inventory_transactions(item_id,batch_id,storage_location_id);
create index items_org_name_idx on public.inventory_items(organisation_id,name);
create index batches_expiry_idx on public.inventory_batches(organisation_id,expires_on) where expires_on is not null;
create index livestock_org_farm_idx on public.livestock_animals(organisation_id,farm_id,status);
create index projects_org_status_idx on public.projects(organisation_id,status);
create index audit_org_time_idx on public.audit_logs(organisation_id,created_at desc);

create or replace function public.has_org_permission(p_org uuid, p_permission text)
returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.organisation_members m join public.role_permissions rp on rp.role_id=m.role_id
 where m.organisation_id=p_org and m.user_id=auth.uid() and m.status='active' and rp.permission_code=p_permission)
$$;
create or replace function public.is_org_member(p_org uuid)
returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.organisation_members where organisation_id=p_org and user_id=auth.uid() and status='active')
$$;

-- Establish isolated RLS access. Mutations are further checked by API/service workflows and database constraints.
alter table public.profiles enable row level security;
create policy profile_read_self on public.profiles for select using(id=auth.uid());
create policy profile_update_self on public.profiles for update using(id=auth.uid()) with check(id=auth.uid());

do $$ declare t text; begin
 foreach t in array array['organisations','organisation_members','invitations','farms','fields','production_seasons','storage_locations','inventory_categories','suppliers','inventory_items','inventory_batches','inventory_transactions','stock_counts','purchase_requisitions','purchase_orders','goods_receipts','livestock_groups','livestock_animals','livestock_events','projects','project_sites','farmer_profiles','distributions','farm_tasks','financial_transactions','audit_logs','sync_operations','notifications'] loop
  execute format('alter table public.%I enable row level security',t);
  if t='organisations' then
   execute 'create policy org_member_read on public.organisations for select using (public.is_org_member(id))';
   execute 'create policy org_create_auth on public.organisations for insert with check (created_by=auth.uid())';
  elsif t='organisation_members' then
   execute 'create policy member_read_org on public.organisation_members for select using (public.is_org_member(organisation_id))';
  elsif t='notifications' then
   execute 'create policy own_notifications on public.notifications for select using (user_id=auth.uid() and public.is_org_member(organisation_id))';
  else
   execute format('create policy org_read on public.%I for select using (public.is_org_member(organisation_id))',t);
  end if;
 end loop;
end $$;
-- Writes to business tables are intentionally routed through authenticated API/RPC workflows, not broad client policies.

create or replace function public.post_inventory_transaction(
 p_organisation_id uuid,p_item_id uuid,p_batch_id uuid,p_storage_location_id uuid,p_movement_type public.inventory_movement_type,
 p_quantity numeric,p_unit text,p_idempotency_key uuid,p_reason text default null,p_reference text default null,p_unit_cost numeric default null,p_currency public.currency_code default null
) returns uuid language plpgsql security definer set search_path=public as $$
declare v_id uuid; v_balance numeric; v_permission text;
begin
 if auth.uid() is null then raise exception 'authentication_required' using errcode='42501'; end if;
 if not public.is_org_member(p_organisation_id) then raise exception 'organisation_access_denied' using errcode='42501'; end if;
 if p_quantity is null or p_quantity<=0 then raise exception 'quantity_must_be_positive' using errcode='22023'; end if;
 if not exists(select 1 from inventory_items where id=p_item_id and organisation_id=p_organisation_id and archived_at is null) then raise exception 'item_not_found' using errcode='22023'; end if;
 v_permission := case when p_movement_type in ('receipt','opening_balance','return') then 'inventory.receive' when p_movement_type in ('adjustment','reversal') then 'inventory.adjust' else 'inventory.issue' end;
 if not public.has_org_permission(p_organisation_id,v_permission) then raise exception 'permission_denied' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended('idem:'||p_organisation_id::text||':'||p_idempotency_key::text,0));
 if exists(select 1 from inventory_transactions where organisation_id=p_organisation_id and idempotency_key=p_idempotency_key) then
   select id into v_id from inventory_transactions where organisation_id=p_organisation_id and idempotency_key=p_idempotency_key; return v_id;
 end if;
 perform pg_advisory_xact_lock(hashtextextended('stock:'||p_organisation_id::text||':'||p_item_id::text||':'||coalesce(p_batch_id::text,'-')||':'||coalesce(p_storage_location_id::text,'-'),0));
 select coalesce(sum(case when movement_type in ('receipt','opening_balance','return','reversal') then quantity else -quantity end),0)
 into v_balance from inventory_transactions where organisation_id=p_organisation_id and item_id=p_item_id and batch_id is not distinct from p_batch_id and storage_location_id is not distinct from p_storage_location_id;
 if p_movement_type in ('issue','distribution','crop_application','feed_consumption','sale','wastage') and v_balance<p_quantity then raise exception 'insufficient_stock' using errcode='22023'; end if;
 insert into inventory_transactions(organisation_id,item_id,batch_id,storage_location_id,movement_type,quantity,unit,unit_cost,currency,reference,reason,idempotency_key,actor_id)
 values(p_organisation_id,p_item_id,p_batch_id,p_storage_location_id,p_movement_type,p_quantity,p_unit,p_unit_cost,p_currency,p_reference,p_reason,p_idempotency_key,auth.uid()) returning id into v_id;
 insert into audit_logs(organisation_id,actor_id,action,entity_type,entity_id,reason,after_data) values(p_organisation_id,auth.uid(),'inventory.'||p_movement_type::text,'inventory_transaction',v_id,p_reason,jsonb_build_object('item_id',p_item_id,'quantity',p_quantity,'batch_id',p_batch_id));
 return v_id;
end $$;
revoke all on function public.post_inventory_transaction(uuid,uuid,uuid,uuid,public.inventory_movement_type,numeric,text,uuid,text,text,numeric,public.currency_code) from public;
grant execute on function public.post_inventory_transaction(uuid,uuid,uuid,uuid,public.inventory_movement_type,numeric,text,uuid,text,text,numeric,public.currency_code) to authenticated;

create or replace view public.inventory_balances with (security_invoker=true) as
select t.organisation_id,t.item_id,t.batch_id,t.storage_location_id,
 sum(case when t.movement_type in ('receipt','opening_balance','return','reversal') then t.quantity else -t.quantity end) as on_hand
from public.inventory_transactions t group by t.organisation_id,t.item_id,t.batch_id,t.storage_location_id;

create or replace function public.protect_inventory_history() returns trigger language plpgsql as $$ begin raise exception 'inventory_ledger_is_append_only_use_reversal'; end $$;
create trigger inventory_transactions_immutable before update or delete on public.inventory_transactions for each row execute function public.protect_inventory_history();

-- Tenant-owned writes are permission-gated in Postgres as well as in the API.
create policy org_update_permission on public.organisations for update using(public.has_org_permission(id,'organisation.manage')) with check(public.has_org_permission(id,'organisation.manage'));
create policy farms_insert_permission on public.farms for insert with check(public.has_org_permission(organisation_id,'farms.manage'));
create policy farms_update_permission on public.farms for update using(public.has_org_permission(organisation_id,'farms.manage')) with check(public.has_org_permission(organisation_id,'farms.manage'));
create policy fields_insert_permission on public.fields for insert with check(public.has_org_permission(organisation_id,'farms.manage'));
create policy fields_update_permission on public.fields for update using(public.has_org_permission(organisation_id,'farms.manage')) with check(public.has_org_permission(organisation_id,'farms.manage'));
create policy seasons_insert_permission on public.production_seasons for insert with check(public.has_org_permission(organisation_id,'farms.manage'));
create policy locations_insert_permission on public.storage_locations for insert with check(public.has_org_permission(organisation_id,'inventory.create'));
create policy categories_insert_permission on public.inventory_categories for insert with check(public.has_org_permission(organisation_id,'inventory.create'));
create policy suppliers_insert_permission on public.suppliers for insert with check(public.has_org_permission(organisation_id,'procurement.create'));
create policy suppliers_update_permission on public.suppliers for update using(public.has_org_permission(organisation_id,'procurement.create')) with check(public.has_org_permission(organisation_id,'procurement.create'));
create policy items_insert_permission on public.inventory_items for insert with check(public.has_org_permission(organisation_id,'inventory.create'));
create policy items_update_permission on public.inventory_items for update using(public.has_org_permission(organisation_id,'inventory.create')) with check(public.has_org_permission(organisation_id,'inventory.create'));
create policy batches_insert_permission on public.inventory_batches for insert with check(public.has_org_permission(organisation_id,'inventory.receive'));
create policy stock_counts_insert_permission on public.stock_counts for insert with check(public.has_org_permission(organisation_id,'inventory.view'));
create policy requisitions_insert_permission on public.purchase_requisitions for insert with check(public.has_org_permission(organisation_id,'procurement.create'));
create policy requisitions_update_permission on public.purchase_requisitions for update using(public.has_org_permission(organisation_id,'procurement.approve')) with check(public.has_org_permission(organisation_id,'procurement.approve'));
create policy livestock_groups_insert_permission on public.livestock_groups for insert with check(public.has_org_permission(organisation_id,'livestock.manage'));
create policy livestock_animals_insert_permission on public.livestock_animals for insert with check(public.has_org_permission(organisation_id,'livestock.manage'));
create policy livestock_animals_update_permission on public.livestock_animals for update using(public.has_org_permission(organisation_id,'livestock.manage')) with check(public.has_org_permission(organisation_id,'livestock.manage'));
create policy livestock_events_insert_permission on public.livestock_events for insert with check(public.has_org_permission(organisation_id,'livestock.manage'));
create policy projects_insert_permission on public.projects for insert with check(public.has_org_permission(organisation_id,'projects.manage'));
create policy project_sites_insert_permission on public.project_sites for insert with check(public.has_org_permission(organisation_id,'projects.manage'));
create policy farmers_insert_permission on public.farmer_profiles for insert with check(public.has_org_permission(organisation_id,'projects.manage'));
create policy financial_insert_permission on public.financial_transactions for insert with check(public.has_org_permission(organisation_id,'finance.create'));
create policy tasks_insert_permission on public.farm_tasks for insert with check(public.has_org_permission(organisation_id,'farms.manage'));
create policy tasks_update_permission on public.farm_tasks for update using(public.has_org_permission(organisation_id,'farms.manage')) with check(public.has_org_permission(organisation_id,'farms.manage'));
create policy audit_insert_permission on public.audit_logs for insert with check(public.is_org_member(organisation_id));
create policy sync_insert_permission on public.sync_operations for insert with check(actor_id=auth.uid() and public.is_org_member(organisation_id));
create policy notification_read_update on public.notifications for update using(user_id=auth.uid()) with check(user_id=auth.uid());

-- An organisation is provisioned with its first owner membership atomically.
create or replace function public.create_organisation(p_name text,p_currency public.currency_code default 'USD') returns uuid
language plpgsql security definer set search_path=public as $$
declare v_org uuid; v_role uuid;
begin
 if auth.uid() is null then raise exception 'authentication_required' using errcode='42501'; end if;
 if length(trim(p_name))<2 then raise exception 'organisation_name_required' using errcode='22023'; end if;
 insert into profiles(id) values(auth.uid()) on conflict(id) do nothing;
 insert into organisations(name,default_currency,created_by) values(trim(p_name),p_currency,auth.uid()) returning id into v_org;
 insert into roles(organisation_id,name,is_system) values(v_org,'Owner',true) returning id into v_role;
 insert into role_permissions(role_id,permission_code) select v_role,code from permissions;
 insert into organisation_members(organisation_id,user_id,role_id,status) values(v_org,auth.uid(),v_role,'active');
 return v_org;
end $$;
revoke all on function public.create_organisation(text,public.currency_code) from public;
grant execute on function public.create_organisation(text,public.currency_code) to authenticated;

-- Child tables are protected through their tenant-owned parent record.
alter table public.requisition_items enable row level security;
create policy requisition_items_read on public.requisition_items for select using(exists(select 1 from purchase_requisitions r where r.id=requisition_id and is_org_member(r.organisation_id)));
create policy requisition_items_write on public.requisition_items for insert with check(exists(select 1 from purchase_requisitions r where r.id=requisition_id and has_org_permission(r.organisation_id,'procurement.create')));
alter table public.purchase_order_items enable row level security;
create policy po_items_read on public.purchase_order_items for select using(exists(select 1 from purchase_orders o where o.id=purchase_order_id and is_org_member(o.organisation_id)));
create policy po_items_write on public.purchase_order_items for insert with check(exists(select 1 from purchase_orders o where o.id=purchase_order_id and has_org_permission(o.organisation_id,'procurement.approve')));
alter table public.goods_receipt_items enable row level security;
create policy receipt_items_read on public.goods_receipt_items for select using(exists(select 1 from goods_receipts g where g.id=goods_receipt_id and is_org_member(g.organisation_id)));
create policy receipt_items_write on public.goods_receipt_items for insert with check(exists(select 1 from goods_receipts g where g.id=goods_receipt_id and has_org_permission(g.organisation_id,'inventory.receive')));
alter table public.stock_count_items enable row level security;
create policy count_items_read on public.stock_count_items for select using(exists(select 1 from stock_counts c where c.id=stock_count_id and is_org_member(c.organisation_id)));
create policy count_items_write on public.stock_count_items for insert with check(exists(select 1 from stock_counts c where c.id=stock_count_id and has_org_permission(c.organisation_id,'inventory.view')));
alter table public.role_permissions enable row level security;
create policy role_permissions_read on public.role_permissions for select using(exists(select 1 from roles r where r.id=role_id and (r.organisation_id is null or is_org_member(r.organisation_id))));
alter table public.roles enable row level security;
create policy roles_read on public.roles for select using(organisation_id is not null and is_org_member(organisation_id));
alter table public.permissions enable row level security;
create policy permissions_read on public.permissions for select to authenticated using(true);

-- Prevent cross-tenant foreign-key substitution even if an application bug supplies foreign IDs.
create unique index farms_org_id_uq on public.farms(organisation_id,id);
create unique index fields_org_id_uq on public.fields(organisation_id,id);
create unique index categories_org_id_uq on public.inventory_categories(organisation_id,id);
create unique index suppliers_org_id_uq on public.suppliers(organisation_id,id);
create unique index items_org_id_uq on public.inventory_items(organisation_id,id);
create unique index batches_org_id_item_uq on public.inventory_batches(organisation_id,id,item_id);
create unique index locations_org_id_uq on public.storage_locations(organisation_id,id);
create unique index groups_org_id_uq on public.livestock_groups(organisation_id,id);
create unique index projects_org_id_uq on public.projects(organisation_id,id);
create unique index project_sites_org_id_uq on public.project_sites(organisation_id,id);
create unique index farmer_org_id_uq on public.farmer_profiles(organisation_id,id);
create unique index trans_org_id_uq on public.inventory_transactions(organisation_id,id);
create unique index requisitions_org_id_uq on public.purchase_requisitions(organisation_id,id);
create unique index pos_org_id_uq on public.purchase_orders(organisation_id,id);
alter table public.fields add constraint fields_farm_org_fk foreign key(organisation_id,farm_id) references public.farms(organisation_id,id);
alter table public.production_seasons add constraint seasons_farm_org_fk foreign key(organisation_id,farm_id) references public.farms(organisation_id,id);
alter table public.storage_locations add constraint locations_farm_org_fk foreign key(organisation_id,farm_id) references public.farms(organisation_id,id);
alter table public.inventory_items add constraint items_category_org_fk foreign key(organisation_id,category_id) references public.inventory_categories(organisation_id,id);
alter table public.inventory_items add constraint items_supplier_org_fk foreign key(organisation_id,supplier_id) references public.suppliers(organisation_id,id);
alter table public.inventory_batches add constraint batches_item_org_fk foreign key(organisation_id,item_id) references public.inventory_items(organisation_id,id);
alter table public.inventory_batches add constraint batches_supplier_org_fk foreign key(organisation_id,supplier_id) references public.suppliers(organisation_id,id);
alter table public.inventory_transactions add constraint tx_item_org_fk foreign key(organisation_id,item_id) references public.inventory_items(organisation_id,id);
alter table public.inventory_transactions add constraint tx_batch_item_org_fk foreign key(organisation_id,batch_id,item_id) references public.inventory_batches(organisation_id,id,item_id);
alter table public.inventory_transactions add constraint tx_storage_org_fk foreign key(organisation_id,storage_location_id) references public.storage_locations(organisation_id,id);
alter table public.purchase_requisitions add constraint requisitions_farm_org_fk foreign key(organisation_id,farm_id) references public.farms(organisation_id,id);
alter table public.purchase_orders add constraint orders_supplier_org_fk foreign key(organisation_id,supplier_id) references public.suppliers(organisation_id,id);
alter table public.purchase_orders add constraint orders_requisition_org_fk foreign key(organisation_id,requisition_id) references public.purchase_requisitions(organisation_id,id);
alter table public.goods_receipts add constraint receipts_order_org_fk foreign key(organisation_id,purchase_order_id) references public.purchase_orders(organisation_id,id);
alter table public.livestock_groups add constraint groups_farm_org_fk foreign key(organisation_id,farm_id) references public.farms(organisation_id,id);
alter table public.livestock_animals add constraint animals_farm_org_fk foreign key(organisation_id,farm_id) references public.farms(organisation_id,id);
alter table public.livestock_animals add constraint animals_group_org_fk foreign key(organisation_id,group_id) references public.livestock_groups(organisation_id,id);
alter table public.project_sites add constraint sites_project_org_fk foreign key(organisation_id,project_id) references public.projects(organisation_id,id);
alter table public.farmer_profiles add constraint farmers_org_fk foreign key(organisation_id) references public.organisations(id);
alter table public.distributions add constraint distributions_project_org_fk foreign key(organisation_id,project_id) references public.projects(organisation_id,id);
alter table public.distributions add constraint distributions_site_org_fk foreign key(organisation_id,project_site_id) references public.project_sites(organisation_id,id);
alter table public.distributions add constraint distributions_farmer_org_fk foreign key(organisation_id,farmer_id) references public.farmer_profiles(organisation_id,id);
alter table public.distributions add constraint distributions_transaction_org_fk foreign key(organisation_id,inventory_transaction_id) references public.inventory_transactions(organisation_id,id);
alter table public.farm_tasks add constraint tasks_farm_org_fk foreign key(organisation_id,farm_id) references public.farms(organisation_id,id);
alter table public.farm_tasks add constraint tasks_field_org_fk foreign key(organisation_id,field_id) references public.fields(organisation_id,id);
alter table public.farm_tasks add constraint tasks_project_org_fk foreign key(organisation_id,project_id) references public.projects(organisation_id,id);
alter table public.financial_transactions add constraint finance_farm_org_fk foreign key(organisation_id,farm_id) references public.farms(organisation_id,id);
alter table public.financial_transactions add constraint finance_project_org_fk foreign key(organisation_id,project_id) references public.projects(organisation_id,id);
alter table public.farm_members enable row level security;
create policy farm_members_read on public.farm_members for select using(exists(select 1 from public.farms f where f.id=farm_id and is_org_member(f.organisation_id)));
create policy farm_members_manage on public.farm_members for insert with check(exists(select 1 from public.farms f where f.id=farm_id and has_org_permission(f.organisation_id,'farms.manage')));

create or replace function public.handle_auth_user_created() returns trigger language plpgsql security definer set search_path=public as $$
begin
 insert into public.profiles(id,full_name) values(new.id,coalesce(new.raw_user_meta_data->>'full_name','')) on conflict(id) do nothing;
 return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_auth_user_created();

insert into public.permissions(code,description) values
 ('inventory.view','View inventory catalogue and balances'),('livestock.view','View livestock records'),('projects.view','View project and beneficiary records'),('finance.approve','Approve financial records') on conflict(code) do nothing;
drop policy org_read on public.inventory_items;
create policy inventory_catalog_read on public.inventory_items for select using(public.has_org_permission(organisation_id,'inventory.view') or public.has_org_permission(organisation_id,'inventory.create'));
drop policy org_read on public.inventory_transactions;
create policy inventory_ledger_read on public.inventory_transactions for select using(public.has_org_permission(organisation_id,'inventory.view') or public.has_org_permission(organisation_id,'inventory.issue') or public.has_org_permission(organisation_id,'inventory.receive'));
drop policy org_read on public.financial_transactions;
create policy finance_records_read on public.financial_transactions for select using(public.has_org_permission(organisation_id,'finance.view') or public.has_org_permission(organisation_id,'finance.create'));
drop policy org_read on public.audit_logs;
create policy audit_records_read on public.audit_logs for select using(public.has_org_permission(organisation_id,'audit.view'));
drop policy org_read on public.livestock_animals;
create policy livestock_records_read on public.livestock_animals for select using(public.has_org_permission(organisation_id,'livestock.view') or public.has_org_permission(organisation_id,'livestock.manage'));
drop policy org_read on public.livestock_groups;
create policy livestock_groups_read on public.livestock_groups for select using(public.has_org_permission(organisation_id,'livestock.view') or public.has_org_permission(organisation_id,'livestock.manage'));
drop policy org_read on public.livestock_events;
create policy livestock_events_read on public.livestock_events for select using(public.has_org_permission(organisation_id,'livestock.view') or public.has_org_permission(organisation_id,'livestock.manage'));
drop policy org_read on public.projects;
create policy project_records_read on public.projects for select using(public.has_org_permission(organisation_id,'projects.view') or public.has_org_permission(organisation_id,'projects.manage'));
drop policy org_read on public.project_sites;
create policy project_sites_read on public.project_sites for select using(public.has_org_permission(organisation_id,'projects.view') or public.has_org_permission(organisation_id,'projects.manage'));
drop policy org_read on public.farmer_profiles;
create policy farmer_records_read on public.farmer_profiles for select using(public.has_org_permission(organisation_id,'projects.view') or public.has_org_permission(organisation_id,'projects.manage'));
drop policy org_read on public.distributions;
create policy distribution_records_read on public.distributions for select using(public.has_org_permission(organisation_id,'projects.view') or public.has_org_permission(organisation_id,'projects.manage') or public.has_org_permission(organisation_id,'distributions.create') or public.has_org_permission(organisation_id,'distributions.acknowledge'));
-- Tenant provisioning and trusted ledger routines are the only supported audit writers.
drop policy if exists org_create_auth on public.organisations;
drop policy if exists audit_insert_permission on public.audit_logs;
drop policy if exists notification_read_update on public.notifications;
create policy notification_owner_update on public.notifications for update using(user_id=auth.uid() and public.is_org_member(organisation_id)) with check(user_id=auth.uid() and public.is_org_member(organisation_id));
revoke all on function public.is_org_member(uuid) from public;
revoke all on function public.has_org_permission(uuid,text) from public;
grant execute on function public.is_org_member(uuid) to authenticated;
grant execute on function public.has_org_permission(uuid,text) to authenticated;
