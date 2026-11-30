import Dexie, { type EntityTable } from 'dexie';
export type QueuedOperation={id:string;organisationId:string;kind:'inventory-transaction';payload:Record<string,unknown>;createdAt:number;attempts:number;lastError?:string;nextAttemptAt?:number};
export type CachedInventory={id:string;organisationId:string;name:string;sku:string|null;unit:string;minimum_stock:number;reorder_quantity:number;on_hand:number};
class FarmStockDB extends Dexie{
 queue!:EntityTable<QueuedOperation,'id'>; inventory!:EntityTable<CachedInventory,'id'>;
 constructor(){super('farmstock-local-v1');this.version(1).stores({queue:'id,organisationId,kind,createdAt',inventory:'id,organisationId,name'});}
}
export const localDb=new FarmStockDB();
export async function queueMovement(organisationId:string,payload:Record<string,unknown>){const id=String(payload.idempotencyKey);await localDb.queue.put({id,organisationId,kind:'inventory-transaction',payload,createdAt:Date.now(),attempts:0});return id;}
