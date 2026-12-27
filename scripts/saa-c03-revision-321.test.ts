import { expect, test } from 'bun:test';
import { readFileSync } from 'node:fs';
import { studyCourses } from '../src/certifications';
import type { Locale } from '../src/locales';
import { isCorrectAnswer, parseQuestions, questionKey } from '../src/questions';
import { assess, minimum } from './question-editorial';
import { checkTranslatedValues } from './question-translation-values';

const archivePath = 'public/courses/saa-c03/archive-2026-12-23-content.json';
const currentPath = 'public/courses/saa-c03/mock-questions.json';
const locales: Locale[] = ['en', 'de', 'es', 'fr', 'it', 'ko', 'pt', 'zh-CN', 'zh-TW'];
const read = (path: string) => parseQuestions(JSON.parse(readFileSync(path, 'utf8')) as unknown);
const archive = read(archivePath);
const current = read(currentPath);
const currentById = new Map(current.map((question) => [question.id, question]));

test('SAA-C03 keeps previous revisions independently gradable in all nine languages', () => {
  expect(archive).toHaveLength(118);
  expect(new Set(archive.map(questionKey)).size).toBe(118);
  expect(studyCourses.find(({ id }) => id === 'saa-c03')?.course?.archives).toContain(
    'courses/saa-c03/archive-2026-12-23-content.json',
  );
  for (const locale of locales) {
    const previous = read(archivePath.replace('public/', `public/translations/${locale}/`));
    const byKey = new Map(previous.map((question) => [questionKey(question), question]));
    let changed = 0;
    for (const old of archive) {
      const saved = byKey.get(questionKey(old));
      const latest = currentById.get(old.id);
      if (!saved || !latest) throw new Error(`Missing revision: ${locale}/${old.id}`);
      expect(latest.revision).toBeGreaterThan(old.revision);
      expect(saved.correct).toEqual(old.correct);
      expect(isCorrectAnswer(saved, old.correct)).toBe(true);
      if (isCorrectAnswer(latest, old.correct)) continue;
      expect(isCorrectAnswer(saved, latest.correct)).toBe(false);
      changed++;
    }
    expect(changed).toBe(9);
  }
});

test('all nine translated SAA-C03 banks preserve the revised 118-question exam', () => {
  const stats = { locales: locales.length, translatedQuestions: 0, failedEditorial: 0 };
  for (const locale of locales) {
    const bank = read(`public/translations/${locale}/courses/saa-c03/mock-questions.json`);
    const byId = new Map(bank.map((question) => [question.id, question]));
    for (const oldQuestion of archive) {
      const source = currentById.get(oldQuestion.id);
      const translated = byId.get(oldQuestion.id);
      expect(source, `${locale}/${oldQuestion.id}`).toBeDefined();
      expect(translated, `${locale}/${oldQuestion.id}`).toBeDefined();
      if (!source || !translated) continue;
      expect(translated.revision, `${locale}/${oldQuestion.id}`).toBe(source.revision);
      expect(translated.correct, `${locale}/${oldQuestion.id}`).toEqual(source.correct);
      expect(
        translated.choices.map(({ id }) => id),
        `${locale}/${oldQuestion.id}`,
      ).toEqual(source.choices.map(({ id }) => id));
      checkTranslatedValues(source, translated, locale);
      const result = assess(translated, source, locale);
      if (!result.pass) stats.failedEditorial++;
      expect(result.prompt, `${locale}/${oldQuestion.id} prompt`).toBeGreaterThanOrEqual(minimum);
      expect(result.answer, `${locale}/${oldQuestion.id} answer`).toBeGreaterThanOrEqual(minimum);
      stats.translatedQuestions++;
    }
  }
  expect(stats).toEqual({ locales: 9, translatedQuestions: 1062, failedEditorial: 0 });
});
