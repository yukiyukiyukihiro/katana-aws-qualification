import { expect, test } from 'bun:test';
import { guestProgressConsentKey } from '../src/progress/guest';
import { qualificationTransferItems } from '../src/qualificationLearning/qualificationTransferKeys';
import { memoryStorage } from './test-helpers';

test('guest qualification records are listed only with consent and with localized titles', () => {
  const disk = memoryStorage({ 'katana.qualification-progress.v1.saa-c03.secure-architecture': '{}' });
  expect(qualificationTransferItems(disk, 'ja').items).toEqual([]);
  disk.setItem(guestProgressConsentKey, 'granted');
  const result = qualificationTransferItems(disk, 'ja');
  expect(result.invalid).toBe(false);
  expect(result.items).toEqual([
    {
      courseId: 'saa-c03',
      unitId: 'secure-architecture',
      title: 'セキュアなアーキテクチャを設計する',
      course: expect.any(String),
    },
  ]);
});

test('unknown qualification records are retained and reported instead of silently imported', () => {
  const disk = memoryStorage({
    [guestProgressConsentKey]: 'granted',
    'katana.qualification-progress.v1.missing.unit': '{}',
  });
  expect(qualificationTransferItems(disk, 'ja')).toEqual({ items: [], invalid: true });
  expect(disk.length).toBe(2);
});
