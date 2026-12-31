import { afterEach, beforeEach, expect, test } from 'bun:test';
import { makeAttempt } from '../src/attempts';
import { historyKey, readHistory, saveAttempt } from '../src/history';
import { clearBrowserLearningRecords } from '../src/learningStorage';
import { practiceDraftKey, readPracticeDraft, writePracticeDraft } from '../src/practiceSessionDraft';
import type { Question } from '../src/questions';
import { canonical } from './question-localization-fixture';
import { memoryStorage } from './test-helpers';

const owner = { kind: 'member', userId: 'user', generation: 1 } as const;
const params = [owner, 'cert', 'study'] as const;
const question = canonical[0];
const draft = { questions: canonical, index: 0, correct: 0 };
const key = () => practiceDraftKey(...params) ?? '';
const original = Object.getOwnPropertyDescriptor(globalThis, 'localStorage');
beforeEach(() => {
  Object.defineProperty(globalThis, 'localStorage', { configurable: true, value: memoryStorage() });
});
afterEach(() => {
  if (original) Object.defineProperty(globalThis, 'localStorage', original);
  else Reflect.deleteProperty(globalThis, 'localStorage');
});

test('legacy storage rejects corrupt history before appending and keeps the original bytes', async () => {
  const valid = makeAttempt([], question, ['B'], 'study', 400, '2026-12-20T10:00:00Z');
  for (const raw of ['{', JSON.stringify([valid, { questionId: 'broken' }])]) {
    localStorage.setItem(historyKey, raw);
    expect(() => readHistory()).toThrow('学習履歴を読み込めませんでした');
    await expect(saveAttempt(question, ['A'], 'study', 100)).rejects.toThrow(
      '学習履歴を読み込めませんでした',
    );
    expect(localStorage.getItem(historyKey)).toBe(raw);
  }
  localStorage.setItem(historyKey, JSON.stringify([valid]));
  expect(readHistory()).toEqual([valid]);
});

test('old drafts reopen with current text and compact saves keep question and choice order', () => {
  const next = { ...question, id: 'other', choices: question.choices.toReversed() };
  const translated = { ...next, prompt: 'Translated', choices: question.choices };
  const answer = makeAttempt([], question, ['B'], 'study', 400, '2026-12-20T10:00:00Z');
  const session = {
    questions: [question, next],
    index: 1,
    correct: 1,
    answers: { 0: answer },
    elapsedMs: { 1: 5200 },
    selections: { 1: ['C'] },
  };
  localStorage.setItem(key(), JSON.stringify(session));
  const expected = { ...session, questions: [question, { ...next, prompt: translated.prompt }] };
  const bank = [translated, question];
  expect(readPracticeDraft(...params, bank)).toEqual(expected);
  writePracticeDraft(...params, session);
  const stored = JSON.parse(localStorage.getItem(key()) ?? 'null');
  expect(stored.questions[1]).toEqual({
    id: next.id,
    revision: next.revision,
    version: next.version,
    choices: [{ id: 'C' }, { id: 'B' }, { id: 'A' }],
  });
  expect(readPracticeDraft(...params, bank)).toEqual(expected);
});

test('incomplete structured answers preserve empty slots', () => {
  const ordering: Question = {
    ...question,
    format: 'ordering',
    prompts: undefined,
    correct: ['B', 'A', 'C'],
  };
  const partial = { ...draft, questions: [ordering], selections: { 0: ['', 'A', ''] } };
  writePracticeDraft(...params, partial);
  expect(readPracticeDraft(...params, [ordering])).toEqual(partial);
});

test('a graded result saved by a previous version is restored once without being resubmitted', () => {
  const answer = makeAttempt([], question, ['B'], 'study', 400, '2026-12-20T10:00:00Z');
  const graded = { ...draft, answers: { 0: answer }, correct: 1 };
  localStorage.setItem(key(), JSON.stringify(graded));
  expect(readPracticeDraft(...params, canonical)).toEqual(graded);
  expect(readPracticeDraft(...params, canonical)).toBeUndefined();
});

test.each([
  { selections: null },
  { selections: { 0: {} } },
  { selections: { 0: ['X'] } },
  { selections: { 0: ['A', 'A'] } },
  { elapsedMs: { 0: -1 } },
  { elapsedMs: { 1: 10 } },
  { answers: { 0: {} } },
  { correct: -1 },
  { correct: 2 },
  { index: 1 },
  { questions: [{ ...question, choices: Array(3).fill(question.choices[0]) }] },
  { questions: [{ ...question, revision: 2 }] },
])('rejects invalid state without affecting another draft (%#)', (patch) => {
  localStorage.setItem('other', 'unchanged');
  localStorage.setItem(key(), JSON.stringify({ ...draft, ...patch }));
  expect(readPracticeDraft(...params, canonical)).toBeUndefined();
  expect(localStorage.getItem(key())).toBeNull();
  expect(localStorage.getItem('other')).toBe('unchanged');
});

test('returning to a graded question or results does not recreate an unsent draft', () => {
  const answer = makeAttempt([], question, ['B'], 'study', 400, '2026-12-20T10:00:00Z');
  writePracticeDraft(...params, { ...draft, answers: { 0: answer }, correct: 1 });
  expect(localStorage.getItem(key())).toBeNull();
  writePracticeDraft(...params, { ...draft, index: 1 });
  expect(localStorage.getItem(key())).toBeNull();
});

test('local reset without a progress store leaves account drafts and slides alone', () => {
  const account = [
    'katana.applied-slides.v1.account.user.lesson',
    'katana.applied-slides.v1.service.member.user.lesson',
    key(),
  ];
  const guest = [
    'katana.applied-slides.v1.guest.lesson',
    'katana.applied-slides.v1.service.guest.lesson',
    'katana.practice-draft.v1.guest.cert.tab.review',
  ];
  for (const id of [...account, ...guest]) localStorage.setItem(id, 'saved');
  clearBrowserLearningRecords();
  for (const id of guest) expect(localStorage.getItem(id)).toBeNull();
  for (const id of account) expect(localStorage.getItem(id)).toBe('saved');
});
