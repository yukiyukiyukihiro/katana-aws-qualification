import type { Attempt, Mode } from './attempts';
import type { PracticeSession } from './practiceSession';
import { validAttempt } from './progress/attemptCodec';
import { localizeSessionQuestions, type SessionQuestion } from './questionPresentation';
import { isAnswerComplete, isCorrectAnswer, type Question } from './questions';

export function encodePracticeDraft(session: PracticeSession) {
  const { index, correct, answers, selections, elapsedMs } = session;
  // 旧形式と同じキーで出題順を残し、本文と解説は復元時に現在の言語の教材から取得する。
  const questions = session.questions.map(({ id, revision, version, choices }) => ({
    id,
    revision,
    version,
    choices: choices.map(({ id }) => ({ id })),
  }));
  return JSON.stringify({ questions, index, correct, answers, selections, elapsedMs });
}

function record(value: unknown): value is Record<string, unknown> {
  return !!value && typeof value === 'object' && !Array.isArray(value);
}

function reference(value: unknown): value is SessionQuestion {
  return (
    record(value) &&
    typeof value.id === 'string' &&
    Number.isSafeInteger(value.revision) &&
    typeof value.version === 'string' &&
    Array.isArray(value.choices) &&
    value.choices.every((choice: unknown) => record(choice) && typeof choice.id === 'string')
  );
}

function validEntries<T>(
  value: unknown,
  questions: Question[],
  valid: (entry: unknown, question: Question) => entry is T,
): value is Record<number, T> | undefined {
  if (value === undefined) return true;
  return (
    record(value) &&
    Object.entries(value).every(([key, entry]) => {
      const index = Number(key);
      return (
        Number.isSafeInteger(index) &&
        String(index) === key &&
        index >= 0 &&
        index < questions.length &&
        valid(entry, questions[index])
      );
    })
  );
}

function selection(value: unknown, question: Question): value is string[] {
  if (!Array.isArray(value) || value.length > question.correct.length) return false;
  const choices = new Set(question.choices.map(({ id }) => id));
  return value.every((id) => (question.format && id === '') || choices.delete(id));
}

function elapsed(value: unknown): value is number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0;
}

export function decodePracticeDraft(
  value: unknown,
  bank: Question[],
  mode: Mode,
): PracticeSession | undefined {
  if (!record(value)) return;
  const { questions: saved, index, correct, answers, selections, elapsedMs } = value;
  if (
    !Array.isArray(saved) ||
    !saved.every(reference) ||
    typeof index !== 'number' ||
    !Number.isSafeInteger(index) ||
    index < 0 ||
    index >= saved.length ||
    typeof correct !== 'number' ||
    !Number.isSafeInteger(correct) ||
    correct < 0 ||
    correct > index + 1
  )
    return;
  const questions = localizeSessionQuestions(saved, bank);
  const answer = (item: unknown, question: Question): item is Attempt =>
    validAttempt(item) &&
    item.mode === mode &&
    item.questionId === question.id &&
    item.questionRevision === question.revision &&
    item.sourceVersion === question.version &&
    isAnswerComplete(question, item.selected) &&
    item.isCorrect === isCorrectAnswer(question, item.selected) &&
    item.reward === Number(item.isCorrect) &&
    item.correct.length === question.correct.length &&
    item.correct.every((id, i) => id === question.correct[i]);
  if (
    questions.some((question, i) => question.version !== saved[i].version) ||
    !validEntries(answers, questions, answer) ||
    !validEntries(selections, questions, selection) ||
    !validEntries(elapsedMs, questions, elapsed) ||
    (answers && Object.keys(answers).some((key) => Number(key) > index)) ||
    correct !== Object.values(answers ?? {}).reduce((sum, item) => sum + item.reward, 0)
  )
    return;
  return { questions, index, correct, answers, selections, elapsedMs };
}
