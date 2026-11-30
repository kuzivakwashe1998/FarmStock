import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import { assertPermission, requireDb } from '../middleware/auth.js';
import { permissionForMovement, transactionInputSchema } from '../services/inventory.js';
const router=Router();
const orgIdSchema=z.string().uuid();
function fail(res:Response,status:number,error:string){return res.status(status).json({error});}
router.get('/me',(req,res)=>res.json({id:req.user?.id,email:req.user?.email}));
router.get('/organisations',async(req,res)=>{
 const db=requireDb(req,res);if(!db)return;
 const {data,error}=await db.from('organisation_members').select('organisation_id,role_id,status,organisations(id,name,default_currency,country_code)').eq('user_id',req.user!.id).eq('status','active');
 if(error)return fail(res,400,'organisations_unavailable');return res.json(data??[]);
});
router.post('/organisations',async(req,res)=>{
 const db=requireDb(req,res);if(!db)return;
 const parsed=z.object({name:z.string().trim().min(2).max(120),currency:z.enum(['USD','ZWG']).default('USD')}).safeParse(req.body);
 if(!parsed.success)return fail(res,400,'invalid_organisation');
 const {data,error}=await db.rpc('create_organisation',{p_name:parsed.data.name,p_currency:parsed.data.currency});
 if(error)return fail(res,400,'organisation_creation_failed');return res.status(201).json({id:data});
});
router.get('/dashboard',async(req,res)=>{
 const db=requireDb(req,res);if(!db)return;
 const org=orgIdSchema.safeParse(req.query.organisationId);if(!org.success)return fail(res,400,'organisation_id_required');
 const [farms,items,batches,txns,tasks,livestock,projects]=await Promise.all([
  db.from('farms').select('id',{count:'exact',head:true}).eq('organisation_id',org.data).is('archived_at',null),
  db.from('inventory_items').select('id,name,unit,minimum_stock',{count:'exact'}).eq('organisation_id',org.data).is('archived_at',null).limit(500),
  db.from('inventory_balances').select('item_id,on_hand').eq('organisation_id',org.data).limit(2000),
  db.from('inventory_transactions').select('id,movement_type,quantity,occurred_at,item_id,items:inventory_items(name,unit)',{count:'exact'}).eq('organisation_id',org.data).order('occurred_at',{ascending:false}).limit(6),
  db.from('farm_tasks').select('id,status',{count:'exact'}).eq('organisation_id',org.data).in('status',['pending','assigned','in_progress']),
  db.from('livestock_animals').select('id',{count:'exact',head:true}).eq('organisation_id',org.data).eq('status','active'),
  db.from('projects').select('id',{count:'exact',head:true}).eq('organisation_id',org.data).eq('status','active')
 ]);
 const errors=[farms,items,batches,txns,tasks,livestock,projects].filter(x=>x.error);if(errors.length)return fail(res,400,'dashboard_data_unavailable');
 const totals=new Map<string,number>();for(const b of batches.data??[])totals.set(b.item_id,(totals.get(b.item_id)??0)+Number(b.on_hand));
 const lowStock=(items.data??[]).map(i=>({...i,on_hand:totals.get(i.id)??0})).filter(i=>i.on_hand<=Number(i.minimum_stock)).slice(0,8);
 return res.json({farms:farms.count??0,inventoryItems:items.count??0,activeTasks:tasks.count??0,activeLivestock:livestock.count??0,activeProjects:projects.count??0,lowStock,recentTransactions:txns.data??[]});
});
router.get('/inventory/items',async(req,res)=>{
 const db=requireDb(req,res);if(!db)return;const org=orgIdSchema.safeParse(req.query.organisationId);if(!org.success)return fail(res,400,'organisation_id_required');
 const search=typeof req.query.search==='string'?req.query.search.trim().slice(0,80):'';
 let query=db.from('inventory_items').select('id,name,sku,unit,minimum_stock,reorder_quantity,description,category_id,supplier_id,created_at').eq('organisation_id',org.data).is('archived_at',null).order('name').range(0,99);
 if(search)query=query.ilike('name',`%${search.replace(/[%_,]/g,'')}%`);
 const {data,error}=await query;if(error)return fail(res,400,'inventory_unavailable');
 const ids=(data??[]).map(i=>i.id);const {data:balances}=ids.length?await db.from('inventory_balances').select('item_id,on_hand').eq('organisation_id',org.data).in('item_id',ids):{data:[] as {item_id:string;on_hand:number}[]};
 const sums=new Map<string,number>();for(const b of balances??[])sums.set(b.item_id,(sums.get(b.item_id)??0)+Number(b.on_hand));
 return res.json((data??[]).map(i=>({...i,on_hand:sums.get(i.id)??0})));
});
router.post('/inventory/items',async(req,res)=>{
 const db=requireDb(req,res);if(!db)return;
 const schema=z.object({organisationId:orgIdSchema,name:z.string().trim().min(2).max(120),sku:z.string().max(60).optional().nullable(),unit:z.string().trim().min(1).max(24),minimumStock:z.coerce.number().min(0).default(0),reorderQuantity:z.coerce.number().min(0).default(0),description:z.string().max(1000).optional(),categoryId:orgIdSchema.optional().nullable()});
 const p=schema.safeParse(req.body);if(!p.success)return fail(res,400,'invalid_inventory_item');if(!await assertPermission(db,req.user!.id,p.data.organisationId,'inventory.create'))return fail(res,403,'permission_denied');
 const d=p.data;const {data,error}=await db.from('inventory_items').insert({organisation_id:d.organisationId,name:d.name,sku:d.sku||null,unit:d.unit,minimum_stock:d.minimumStock,reorder_quantity:d.reorderQuantity,description:d.description,category_id:d.categoryId??null}).select('id,name,sku,unit,minimum_stock,reorder_quantity').single();
 if(error)return fail(res,400,'inventory_item_create_failed');return res.status(201).json({...data,on_hand:0});
});
router.post('/inventory/transactions',async(req,res)=>{
 const db=requireDb(req,res);if(!db)return;
 const p=transactionInputSchema.safeParse(req.body);
 if(!p.success)return fail(res,400,'invalid_inventory_transaction');const d=p.data;
 const permission=permissionForMovement(d.movementType);
 if(!await assertPermission(db,req.user!.id,d.organisationId,permission))return fail(res,403,'permission_denied');
 const {data,error}=await db.rpc('post_inventory_transaction',{p_organisation_id:d.organisationId,p_item_id:d.itemId,p_batch_id:d.batchId??null,p_storage_location_id:d.storageLocationId??null,p_movement_type:d.movementType,p_quantity:d.quantity,p_unit:d.unit,p_idempotency_key:d.idempotencyKey,p_reason:d.reason??null,p_reference:d.reference??null,p_unit_cost:d.unitCost??null,p_currency:d.currency??null});
 if(error){const status=error.code==='42501'?403:error.message.includes('insufficient_stock')?409:400;return fail(res,status,error.message.includes('insufficient_stock')?'insufficient_stock':error.message.includes('permission_denied')?'permission_denied':'transaction_rejected');}
 return res.status(201).json({id:data,idempotencyKey:d.idempotencyKey,status:'posted'});
});
router.get('/farms',async(req,res)=>{
 const db=requireDb(req,res);if(!db)return;const org=orgIdSchema.safeParse(req.query.organisationId);if(!org.success)return fail(res,400,'organisation_id_required');
 const {data,error}=await db.from('farms').select('id,name,farm_type,district,province,area_hectares,created_at').eq('organisation_id',org.data).is('archived_at',null).order('name');if(error)return fail(res,400,'farms_unavailable');return res.json(data??[]);
});
router.post('/farms',async(req,res)=>{
 const db=requireDb(req,res);if(!db)return;const p=z.object({organisationId:orgIdSchema,name:z.string().trim().min(2).max(120),farmType:z.string().max(80).optional(),district:z.string().max(80).optional(),province:z.string().max(80).optional(),areaHectares:z.coerce.number().nonnegative().optional()}).safeParse(req.body);
 if(!p.success)return fail(res,400,'invalid_farm');if(!await assertPermission(db,req.user!.id,p.data.organisationId,'farms.manage'))return fail(res,403,'permission_denied');const d=p.data;
 const {data,error}=await db.from('farms').insert({organisation_id:d.organisationId,name:d.name,farm_type:d.farmType,district:d.district,province:d.province,area_hectares:d.areaHectares}).select('id,name,farm_type,district,province,area_hectares').single();if(error)return fail(res,400,'farm_create_failed');return res.status(201).json(data);
});

router.get('/suppliers',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const o=orgIdSchema.safeParse(req.query.organisationId);if(!o.success)return fail(res,400,'organisation_id_required');const {data,error}=await db.from('suppliers').select('id,name,contact_name,phone,email,verification_status').eq('organisation_id',o.data).is('archived_at',null).order('name').limit(100);if(error)return fail(res,400,'suppliers_unavailable');return res.json(data??[]);});
router.post('/suppliers',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const p=z.object({organisationId:orgIdSchema,name:z.string().trim().min(2).max(120),contactName:z.string().max(120).optional(),phone:z.string().max(32).optional(),email:z.string().email().optional().or(z.literal(''))}).safeParse(req.body);if(!p.success)return fail(res,400,'invalid_supplier');if(!await assertPermission(db,req.user!.id,p.data.organisationId,'procurement.create'))return fail(res,403,'permission_denied');const d=p.data;const {data,error}=await db.from('suppliers').insert({organisation_id:d.organisationId,name:d.name,contact_name:d.contactName,phone:d.phone,email:d.email||null}).select('id,name,contact_name,phone,email,verification_status').single();if(error)return fail(res,400,'supplier_create_failed');return res.status(201).json(data);});
router.get('/tasks',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const o=orgIdSchema.safeParse(req.query.organisationId);if(!o.success)return fail(res,400,'organisation_id_required');const {data,error}=await db.from('farm_tasks').select('id,title,status,priority,due_at,farm_id,created_at').eq('organisation_id',o.data).order('created_at',{ascending:false}).limit(100);if(error)return fail(res,400,'tasks_unavailable');return res.json(data??[]);});
router.post('/tasks',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const p=z.object({organisationId:orgIdSchema,farmId:orgIdSchema,title:z.string().trim().min(2).max(160),description:z.string().max(1000).optional(),priority:z.enum(['low','normal','high','urgent']).default('normal'),dueAt:z.string().datetime().optional()}).safeParse(req.body);if(!p.success)return fail(res,400,'invalid_task');if(!await assertPermission(db,req.user!.id,p.data.organisationId,'farms.manage'))return fail(res,403,'permission_denied');const d=p.data;const {data,error}=await db.from('farm_tasks').insert({organisation_id:d.organisationId,farm_id:d.farmId,title:d.title,description:d.description,priority:d.priority,due_at:d.dueAt,created_by:req.user!.id}).select('id,title,status,priority,due_at,farm_id').single();if(error)return fail(res,400,'task_create_failed');return res.status(201).json(data);});
router.get('/livestock',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const o=orgIdSchema.safeParse(req.query.organisationId);if(!o.success)return fail(res,400,'organisation_id_required');const {data,error}=await db.from('livestock_animals').select('id,tag_number,species,breed,sex,status,farm_id,group_id,date_of_birth').eq('organisation_id',o.data).order('created_at',{ascending:false}).limit(100);if(error)return fail(res,400,'livestock_unavailable');return res.json(data??[]);});
router.post('/livestock',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const p=z.object({organisationId:orgIdSchema,farmId:orgIdSchema,species:z.string().trim().min(2).max(80),tagNumber:z.string().max(60).optional(),breed:z.string().max(80).optional(),sex:z.enum(['female','male','unknown']).default('unknown'),dateOfBirth:z.string().date().optional()}).safeParse(req.body);if(!p.success)return fail(res,400,'invalid_animal');if(!await assertPermission(db,req.user!.id,p.data.organisationId,'livestock.manage'))return fail(res,403,'permission_denied');const d=p.data;const {data,error}=await db.from('livestock_animals').insert({organisation_id:d.organisationId,farm_id:d.farmId,species:d.species,tag_number:d.tagNumber||null,breed:d.breed,sex:d.sex,date_of_birth:d.dateOfBirth||null}).select('id,tag_number,species,breed,sex,status,farm_id,date_of_birth').single();if(error)return fail(res,400,'animal_create_failed');return res.status(201).json(data);});
router.get('/projects',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const o=orgIdSchema.safeParse(req.query.organisationId);if(!o.success)return fail(res,400,'organisation_id_required');const {data,error}=await db.from('projects').select('id,name,code,funder,status,starts_on,ends_on,budget,currency').eq('organisation_id',o.data).order('created_at',{ascending:false}).limit(100);if(error)return fail(res,400,'projects_unavailable');return res.json(data??[]);});
router.post('/projects',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const p=z.object({organisationId:orgIdSchema,name:z.string().trim().min(2).max(160),code:z.string().max(40).optional(),funder:z.string().max(120).optional(),currency:z.enum(['USD','ZWG']).default('USD'),budget:z.coerce.number().nonnegative().optional(),startsOn:z.string().date().optional(),endsOn:z.string().date().optional()}).safeParse(req.body);if(!p.success)return fail(res,400,'invalid_project');if(!await assertPermission(db,req.user!.id,p.data.organisationId,'projects.manage'))return fail(res,403,'permission_denied');const d=p.data;const {data,error}=await db.from('projects').insert({organisation_id:d.organisationId,name:d.name,code:d.code,funder:d.funder,currency:d.currency,budget:d.budget,starts_on:d.startsOn,ends_on:d.endsOn}).select('id,name,code,funder,status,starts_on,ends_on,budget,currency').single();if(error)return fail(res,400,'project_create_failed');return res.status(201).json(data);});
router.get('/finance',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const o=orgIdSchema.safeParse(req.query.organisationId);if(!o.success)return fail(res,400,'organisation_id_required');const {data,error}=await db.from('financial_transactions').select('id,transaction_type,category,description,amount,currency,occurred_on').eq('organisation_id',o.data).order('occurred_on',{ascending:false}).limit(100);if(error)return fail(res,400,'finance_unavailable');return res.json(data??[]);});
router.post('/finance',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const p=z.object({organisationId:orgIdSchema,type:z.enum(['income','expense']),category:z.string().trim().min(2).max(80),description:z.string().trim().min(2).max(240),amount:z.coerce.number().nonnegative(),currency:z.enum(['USD','ZWG']),occurredOn:z.string().date()}).safeParse(req.body);if(!p.success)return fail(res,400,'invalid_financial_transaction');if(!await assertPermission(db,req.user!.id,p.data.organisationId,'finance.create'))return fail(res,403,'permission_denied');const d=p.data;const {data,error}=await db.from('financial_transactions').insert({organisation_id:d.organisationId,transaction_type:d.type,category:d.category,description:d.description,amount:d.amount,currency:d.currency,occurred_on:d.occurredOn,created_by:req.user!.id}).select('id,transaction_type,category,description,amount,currency,occurred_on').single();if(error)return fail(res,400,'financial_transaction_create_failed');return res.status(201).json(data);});
router.get('/procurement/requisitions',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const o=orgIdSchema.safeParse(req.query.organisationId);if(!o.success)return fail(res,400,'organisation_id_required');const {data,error}=await db.from('purchase_requisitions').select('id,status,currency,needed_by,purpose,created_at').eq('organisation_id',o.data).order('created_at',{ascending:false}).limit(100);if(error)return fail(res,400,'requisitions_unavailable');return res.json(data??[]);});
router.post('/procurement/requisitions',async(req,res)=>{const db=requireDb(req,res);if(!db)return;const p=z.object({organisationId:orgIdSchema,farmId:orgIdSchema.optional(),currency:z.enum(['USD','ZWG']),neededBy:z.string().date().optional(),purpose:z.string().trim().min(3).max(500)}).safeParse(req.body);if(!p.success)return fail(res,400,'invalid_requisition');if(!await assertPermission(db,req.user!.id,p.data.organisationId,'procurement.create'))return fail(res,403,'permission_denied');const d=p.data;const {data,error}=await db.from('purchase_requisitions').insert({organisation_id:d.organisationId,farm_id:d.farmId??null,requested_by:req.user!.id,currency:d.currency,needed_by:d.neededBy,purpose:d.purpose}).select('id,status,currency,needed_by,purpose,created_at').single();if(error)return fail(res,400,'requisition_create_failed');return res.status(201).json(data);});

router.get('/reports/stock',async(req,res)=>{
 const db=requireDb(req,res);if(!db)return;const org=orgIdSchema.safeParse(req.query.organisationId);if(!org.success)return fail(res,400,'organisation_id_required');
 const {data,error}=await db.from('inventory_balances').select('item_id,batch_id,storage_location_id,on_hand').eq('organisation_id',org.data).order('item_id').limit(1000);if(error)return fail(res,400,'stock_report_unavailable');const ids=[...new Set((data??[]).map(r=>r.item_id))];const {data:items}=ids.length?await db.from('inventory_items').select('id,name,unit,minimum_stock').in('id',ids):{data:[] as any[]};const byId=new Map((items??[]).map(i=>[i.id,i]));return res.json((data??[]).map(row=>({...row,items:byId.get(row.item_id)??null})));
});
export default router;
