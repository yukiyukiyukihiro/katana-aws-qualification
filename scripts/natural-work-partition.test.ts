import { expect, test } from 'bun:test';
import type { NarrativeUnit } from './fundamentals-translation-data';
import { lessonReviewBatches } from './natural-lesson-review';
import {
  hasCachedWork,
  isMissingFile,
  partitionWork,
  uniqueKeyBatches,
  workPartition,
} from './natural-work-partition';

const items = ['00000000', '00000001', '00000002', '00000003', '00000004', '00000005'];

test('partitions every unique work key exactly once', () => {
  const partitions = [0, 1, 2].map((index) => partitionWork(items, 3, index, (item) => item));
  expect(partitions.flat().sort()).toEqual(items);
  expect(new Set(partitions.flat()).size).toBe(items.length);
  expect(partitions.every((partition) => partition.length === 2)).toBe(true);
});

test('partitioning is stable and rejects invalid input', () => {
  expect(workPartition('abcdef12deadbeef', 4)).toBe(2);
  expect(() => workPartition('not-a-hash', 2)).toThrow('hexadecimal');
  expect(() => partitionWork(items, 0, 0, (item) => item)).toThrow('positive integer');
  expect(() => partitionWork(items, 2, 2, (item) => item)).toThrow('out of range');
  expect(() => partitionWork(['00000000', '00000000'], 2, 0, (item) => item)).toThrow(
    'Duplicate work key',
  );
});

test('only a missing-file error is treated as an absent cache', () => {
  expect(isMissingFile(Object.assign(new Error('missing'), { code: 'ENOENT' }))).toBe(true);
  expect(isMissingFile(Object.assign(new Error('permission'), { code: 'EACCES' }))).toBe(false);
  expect(isMissingFile(new SyntaxError('broken JSON'))).toBe(false);
});

test('batches avoid duplicate canonical IDs while retaining every item', () => {
  const source = [
    { id: 'q1', value: 1 },
    { id: 'q1', value: 2 },
    { id: 'q2', value: 3 },
    { id: 'q3', value: 4 },
  ];
  const batches = uniqueKeyBatches(source, 3, (item) => item.id);
  expect(batches.map((batch) => batch.map((item) => item.value))).toEqual([[1, 3, 4], [2]]);
  expect(batches.flat()).toHaveLength(source.length);
  expect(() => uniqueKeyBatches(source, 0, (item) => item.id)).toThrow('positive integer');
});

test('lesson review batches never place the same question ID together', () => {
  const unit = (hash: string, id: string) => ({ hash, context: { id, prompt: id } }) as NarrativeUnit;
  const batches = lessonReviewBatches(
    [unit('00000001', 'q1'), unit('00000002', 'q1'), unit('00000003', 'q2')],
    2,
  );
  expect(batches.map((batch) => batch.map((item) => item.hash))).toEqual([
    ['00000001', '00000003'],
    ['00000002'],
  ]);
});

test('generation can fill missing caches but never replace invalid reviews', async () => {
  const missing = Object.assign(new Error('missing'), { code: 'ENOENT' });
  expect(await hasCachedWork(async () => 'valid')).toBe(true);
  expect(await hasCachedWork(() => Promise.reject(missing))).toBe(false);
  await expect(hasCachedWork(async () => JSON.parse('{'))).rejects.toThrow(SyntaxError);
});
