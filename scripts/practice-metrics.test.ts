import { expect, test } from 'bun:test';
import type { Attempt } from '../src/attempts';
import { practiceMetrics } from '../src/practiceSession';
import { examQuestion, memberAttempt } from './progress-store-fixture';

const question = (id: string, revision: number) => ({ ...examQuestion, id, revision });

function attempt(
  questionId: string,
  questionRevision: number,
  isCorrect: boolean,
  mode: Attempt['mode'],
  answeredAt: string,
): Attempt {
  return {
    ...memberAttempt,
    questionId,
    questionRevision,
    answeredAt,
    selected: isCorrect ? ['a'] : ['b'],
    isCorrect,
    mode,
    reviewCorrect: mode === 'review' ? isCorrect : null,
    reward: isCorrect ? 1 : 0,
  };
}

test('practice metrics keeps revision, archive, latest-review, stable-order, and rate semantics', () => {
  const current = [question('q2', 1), question('q1', 2)];
  const archived = [question('q1', 1), question('q3', 1)];
  const history = [
    attempt('q1', 1, false, 'study', '2026-12-01T00:00:00.000Z'),
    attempt('q1', 2, false, 'review', '2026-12-02T00:00:00.000Z'),
    attempt('q1', 2, true, 'review', '2026-12-02T00:00:00.000Z'),
    attempt('q2', 1, false, 'study', '2026-12-03T00:00:00.000Z'),
    attempt('q3', 1, true, 'study', '2026-12-04T00:00:00.000Z'),
    attempt('other-cert-q', 1, true, 'study', '2026-12-05T00:00:00.000Z'),
  ];

  const result = practiceMetrics(history, current, archived);

  expect(result.answerCount).toBe(5);
  expect(result.rate).toBe('40%');
  expect(result.review[1].lastReview).toBe(history[2]);
  expect(
    result.review.map(({ question, wrong, lastReview }) => [question.id, wrong, lastReview?.mode]),
  ).toEqual([
    ['q2', 1, undefined],
    ['q1', 1, 'review'],
  ]);
  expect([...result.courseIds].sort()).toEqual(['q1', 'q2', 'q3']);
});

test('empty history has no review and an em dash rate', () => {
  const result = practiceMetrics([], [question('q1', 1)], []);

  expect(result.answerCount).toBe(0);
  expect(result.rate).toBe('—');
  expect(result.review).toEqual([]);
});

test('history question ids are not repeatedly scanned once per question', () => {
  let reads = 0;
  const history = Array.from({ length: 6 }, (_, index) => {
    const value = attempt(
      `q${(index % 3) + 1}`,
      1,
      index % 2 === 0,
      'study',
      `2026-12-0${index + 1}T00:00:00.000Z`,
    );
    return Object.defineProperty(value, 'questionId', {
      configurable: true,
      get() {
        reads += 1;
        return `q${(index % 3) + 1}`;
      },
    });
  });

  const result = practiceMetrics(history, [question('q1', 1), question('q2', 1), question('q3', 1)], []);

  expect(result.review.map((item) => item.wrong)).toEqual([1, 1, 1]);
  expect(reads).toBeLessThanOrEqual(history.length * 2);
});
