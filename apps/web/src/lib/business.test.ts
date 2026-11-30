import { describe, expect, it } from 'vitest';
import { calculateAvailable, calculateDiscrepancyRate, calculateInventoryBalance, calculateLivestockClosing } from '@farmstock/shared';

describe('FarmStock deterministic business calculations',()=>{
 it('separates available stock from reservations and unusable quantities',()=>{expect(calculateAvailable(20,4,3)).toBe(13);expect(calculateAvailable(3,5)).toBe(0);});
 it('rejects invalid stock quantities',()=>{expect(()=>calculateAvailable(-1,0)).toThrow();});
 it('calculates inventory balances from append-only positive quantity entries',()=>{expect(calculateInventoryBalance([{movement:'receipt',quantity:15},{movement:'issue',quantity:4},{movement:'return',quantity:1}])).toBe(12);});
 it('rejects ledger quantities that would leave negative stock',()=>{expect(()=>calculateInventoryBalance([{movement:'issue',quantity:1}])).toThrow();});
 it('calculates discrepancy and explicitly handles zero expected stock',()=>{expect(calculateDiscrepancyRate(80,72)).toBe(10);expect(calculateDiscrepancyRate(0,0)).toBe(0);expect(calculateDiscrepancyRate(0,2)).toBeNull();});
 it('reconciles livestock without permitting negative closing quantities',()=>{expect(calculateLivestockClosing(12,2,3,1,1,0)).toBe(15);expect(()=>calculateLivestockClosing(1,0,0,2,0,0)).toThrow();});
});
