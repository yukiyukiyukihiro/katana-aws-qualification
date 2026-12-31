import { expect, test } from 'bun:test';
import { createProgressStore, type ProgressRpcClient, setGuestProgressConsent } from '../src/progress';
import { resetProgressWithDrafts } from '../src/progress/storeReset';
import { memoryStorage, rpcFixture } from './test-helpers';

const historyKey = 'saa-study.attempts.v1';
const profileKey = 'katana.certification-profile.v1';
const indexKey = 'saa-study.incorrect.v1';
const legacyExamKey = 'saa-study.exam.v1';
const examKey = 'katana.certification-exam.v1.saa-c03';
const guestDraft = 'katana.practice-draft.v1.guest.saa-c03.tab.study';
const memberDraft = 'katana.practice-draft.v1.member.member-a.saa-c03.tab.study';
const otherDraft = 'katana.practice-draft.v1.member.member-ab.saa-c03.tab.review';
const learningKeys = [historyKey, profileKey, indexKey, legacyExamKey, examKey, guestDraft];

test('unavailable local draft storage does not report a completed member reset as failed', async () => {
  const owner = { kind: 'member', userId: 'member-a', generation: 1 } as const;
  const unavailable = () => {
    throw new DOMException('Storage blocked', 'SecurityError');
  };
  for (const operation of ['key', 'removeItem']) {
    const local = memoryStorage();
    local.setItem(memberDraft, 'saved');
    const blocked = { ...local, [operation]: unavailable };
    await expect(resetProgressWithDrafts(async () => {}, owner, blocked)).resolves.toBeUndefined();
  }
});

function memberClient(): ProgressRpcClient {
  return rpcFixture((name) => {
    if (name === 'initialize_learning_state') return 1;
    if (name === 'load_roadmap_profile_snapshot_v2') return [];
    if (name === 'reset_my_learning_data') return 2;
    throw new Error(`unexpected rpc: ${name}`);
  });
}

test('guest reset purges learning data after consent withdrawal without touching unrelated keys', async () => {
  const local = memoryStorage();
  setGuestProgressConsent(local, true);
  for (const key of learningKeys) local.setItem(key, JSON.stringify({ key }));
  local.setItem('katana-aws:analytics-consent', 'granted');
  local.setItem('katana-theme', 'dark');
  local.setItem(memberDraft, 'saved');
  const guest = createProgressStore({
    isCurrent: () => true,
    owner: { kind: 'guest', generation: 1 },
    storage: local,
  });
  await guest.initialize();
  setGuestProgressConsent(local, false);
  await guest.reset();
  for (const key of learningKeys) expect(local.getItem(key)).toBeNull();
  expect(local.getItem(memberDraft)).toBe('saved');
  expect(local.getItem('katana-aws:analytics-consent')).toBe('granted');
  expect(local.getItem('katana-theme')).toBe('dark');
  setGuestProgressConsent(local, true);
  const reloaded = createProgressStore({
    isCurrent: () => true,
    owner: { kind: 'guest', generation: 1 },
    storage: local,
  });
  await reloaded.initialize();
  expect(reloaded.getSnapshot().attempts).toEqual([]);
  expect(reloaded.readGuestExam(examKey)).toBeUndefined();
});

test('member reset leaves guest learning records untouched', async () => {
  const local = memoryStorage();
  local.setItem(memberDraft, 'saved');
  local.setItem(otherDraft, 'other');
  for (const key of learningKeys) local.setItem(key, JSON.stringify({ key }));
  const member = createProgressStore({
    client: memberClient(),
    isCurrent: () => true,
    owner: { kind: 'member', generation: 1, userId: 'member-a' },
    storage: local,
  });
  await member.initialize();
  await member.reset();
  expect(local.getItem(memberDraft)).toBeNull();
  expect(local.getItem(otherDraft)).toBe('other');
  expect(learningKeys.map((key) => local.getItem(key))).toEqual(
    learningKeys.map((key) => JSON.stringify({ key })),
  );
});
