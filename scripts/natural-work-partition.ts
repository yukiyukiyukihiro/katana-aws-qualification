import assert from 'node:assert/strict';

export function isMissingFile(error: unknown): boolean {
  return error instanceof Error && 'code' in error && error.code === 'ENOENT';
}

export async function hasCachedWork(read: () => Promise<unknown>) {
  try {
    await read();
    return true;
  } catch (error) {
    if (isMissingFile(error)) return false;
    throw error;
  }
}

function validPartition(count: number, index: number) {
  assert(Number.isSafeInteger(count) && count > 0, 'Partition count must be a positive integer');
  assert(Number.isSafeInteger(index) && index >= 0 && index < count, 'Partition index is out of range');
}

export function workPartition(hash: string, count: number): number {
  assert(/^[0-9a-f]{8,}$/i.test(hash), 'Work key must start with hexadecimal characters');
  validPartition(count, 0);
  return Number.parseInt(hash.slice(0, 8), 16) % count;
}

export function partitionWork<T>(
  items: readonly T[],
  count: number,
  index: number,
  keyOf: (item: T) => string,
): T[] {
  validPartition(count, index);
  const keys = new Set<string>();
  for (const item of items) {
    const key = keyOf(item);
    assert(key && !keys.has(key), `Duplicate work key: ${key}`);
    keys.add(key);
  }
  return items.filter((item) => workPartition(keyOf(item), count) === index);
}

export function uniqueKeyBatches<T>(
  items: readonly T[],
  size: number,
  keyOf: (item: T) => string,
): T[][] {
  assert(Number.isSafeInteger(size) && size > 0, 'Batch size must be a positive integer');
  const batches: T[][] = [];
  for (const item of items) {
    const key = keyOf(item);
    assert(key, 'Batch key must not be empty');
    const batch = batches.find(
      (candidate) => candidate.length < size && !candidate.some((entry) => keyOf(entry) === key),
    );
    if (batch) batch.push(item);
    else batches.push([item]);
  }
  return batches;
}
