import { examDomainOf, isCorrectAnswer, type Question, questionKey } from './questions';

export type Mode = 'study' | 'review';
export type Attempt = {
  schemaVersion: 1;
  questionId: string;
  questionRevision: number;
  category: string;
  sourceVersion: string;
  answeredAt: string;
  selected: string[];
  correct: string[];
  format?: Question['format'];
  isCorrect: boolean;
  durationMs: number;
  attemptNumber: number;
  priorIncorrectCount: number;
  mode: Mode | 'exam';
  examId?: string;
  reviewCorrect: boolean | null;
  reward: 0 | 1;
};

type AttemptStats = { total: number; wrong: number; lastReview: Attempt | undefined };

function addAttempt(stats: AttemptStats, attempt: Attempt) {
  stats.total++;
  if (!attempt.isCorrect) stats.wrong++;
  if (
    attempt.mode === 'review' &&
    (!stats.lastReview || Date.parse(attempt.answeredAt) >= Date.parse(stats.lastReview.answeredAt))
  )
    stats.lastReview = attempt;
}

export function statsByQuestion(history: Attempt[]) {
  const result = new Map<string, AttemptStats>();
  for (const attempt of history) {
    const key = questionKey({ id: attempt.questionId, revision: attempt.questionRevision });
    let stats = result.get(key);
    if (!stats) {
      stats = { total: 0, wrong: 0, lastReview: undefined };
      result.set(key, stats);
    }
    addAttempt(stats, attempt);
  }
  return result;
}

export function statsFor(history: Attempt[], question: Question) {
  const stats: AttemptStats = { total: 0, wrong: 0, lastReview: undefined };
  for (const attempt of history) {
    if (attempt.questionId === question.id && attempt.questionRevision === question.revision)
      addAttempt(stats, attempt);
  }
  return stats;
}

export function makeAttempt(
  history: Attempt[],
  question: Question,
  selected: string[],
  mode: Attempt['mode'],
  durationMs: number,
  answeredAt: string,
  examId?: string,
): Attempt {
  const stats = statsFor(history, question);
  const correct = question.correct;
  const isCorrect = isCorrectAnswer(question, selected);
  return {
    schemaVersion: 1,
    questionId: question.id,
    questionRevision: question.revision,
    category: question.locale ? examDomainOf(question) : question.category,
    sourceVersion: question.version,
    answeredAt,
    selected,
    correct,
    ...(question.format ? { format: question.format } : {}),
    isCorrect,
    durationMs,
    attemptNumber: stats.total + 1,
    priorIncorrectCount: stats.wrong,
    mode,
    reviewCorrect: mode === 'review' ? isCorrect : null,
    reward: isCorrect ? 1 : 0,
    ...(examId === undefined ? {} : { examId }),
  };
}
