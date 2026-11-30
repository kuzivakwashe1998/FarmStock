export const currencies = ['USD', 'ZWG'] as const;
export type Currency = (typeof currencies)[number];
export type InventoryMovementType = 'receipt' | 'issue' | 'wastage' | 'return' | 'adjustment' | 'reversal' | 'distribution';
export const movementTypes: readonly InventoryMovementType[] = ['receipt', 'issue', 'wastage', 'return', 'adjustment', 'reversal', 'distribution'];

export function calculateAvailable(onHand: number, reserved: number, unusable = 0): number {
  if (![onHand, reserved, unusable].every(Number.isFinite) || onHand < 0 || reserved < 0 || unusable < 0) throw new Error('Stock values must be non-negative finite numbers');
  return Math.max(0, onHand - reserved - unusable);
}

export function calculateInventoryBalance(entries: Array<{ movement: InventoryMovementType; quantity: number }>): number {
  let balance = 0;
  for (const entry of entries) {
    if (!Number.isFinite(entry.quantity) || entry.quantity <= 0) throw new Error('Ledger quantities must be positive finite numbers');
    const sign = ['receipt', 'return', 'reversal'].includes(entry.movement) ? 1 : -1;
    balance += sign * entry.quantity;
    if (balance < 0) throw new Error('Ledger movements exceed available stock');
  }
  return balance;
}

export function calculateDiscrepancyRate(expected: number, counted: number): number | null {
  if (expected < 0 || counted < 0) throw new Error('Quantities cannot be negative');
  if (expected === 0) return counted === 0 ? 0 : null;
  return Math.abs(expected - counted) / expected * 100;
}

export function calculateLivestockClosing(opening: number, purchases: number, births: number, sales: number, deaths: number, otherOut: number): number {
  const values = [opening, purchases, births, sales, deaths, otherOut];
  if (!values.every(Number.isInteger) || values.some(value => value < 0)) throw new Error('Livestock counts must be non-negative whole numbers');
  const closing = opening + purchases + births - sales - deaths - otherOut;
  if (closing < 0) throw new Error('Movements exceed the opening balance');
  return closing;
}
