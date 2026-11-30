import { describe,expect,it } from 'vitest';
import { permissionForMovement,transactionInputSchema } from './inventory.js';
const uuid='8e1a2153-9ed5-41a6-950a-84086b34f135';
describe('inventory API validation and permission routing',()=>{
 it('requires tenant, catalogue item, stable idempotency key and positive quantity',()=>{
  expect(transactionInputSchema.safeParse({organisationId:uuid,itemId:uuid,movementType:'receipt',quantity:'4.5',unit:'kg',idempotencyKey:uuid}).success).toBe(true);
  expect(transactionInputSchema.safeParse({organisationId:uuid,itemId:uuid,movementType:'issue',quantity:0,unit:'kg',idempotencyKey:uuid}).success).toBe(false);
 });
 it('rejects malformed identifiers and unsupported movements',()=>{
  expect(transactionInputSchema.safeParse({organisationId:'bad',itemId:uuid,movementType:'transfer',quantity:1,unit:'kg',idempotencyKey:uuid}).success).toBe(false);
 });
 it('maps stock receipt, consumption and adjustment onto distinct permissions',()=>{
  expect(permissionForMovement('receipt')).toBe('inventory.receive');
  expect(permissionForMovement('distribution')).toBe('inventory.issue');
  expect(permissionForMovement('adjustment')).toBe('inventory.adjust');
 });
});
