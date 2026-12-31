import { profileKey } from './assessment';
import { clearGuestLearningMemory } from './progress/guestMemoryLifecycle';
import type { ProgressOwner } from './progress/types';

export const historyKey = 'saa-study.attempts.v1';
export const legacyExamKey = 'saa-study.exam.v1';
export const examKeyPrefix = 'katana.certification-exam.v1.';
export const legacyIncorrectIndex = 'saa-study.incorrect.v1';
export const guestLessonPrefix = 'katana.fundamentals-progress.v1.';
export const qualificationProgressPrefix = 'katana.qualification-progress.v1.';
export const lessonRecordPrefix = 'katana.fundamentals-record-asset.v1.';
export const appliedSlidePrefix = 'katana.applied-slides.v1.';
export const practiceDraftPrefix = 'katana.practice-draft.v1.';
export const guestPracticeDraftPrefix = `${practiceDraftPrefix}guest.`;

export function practiceOwnerPrefix(owner: ProgressOwner) {
  return owner.kind === 'member'
    ? `${practiceDraftPrefix}member.${owner.userId}.`
    : guestPracticeDraftPrefix;
}

export function clearBrowserLearningRecords() {
  const keys = [historyKey, profileKey, legacyIncorrectIndex, legacyExamKey];
  for (let index = 0; index < localStorage.length; index++) {
    const key = localStorage.key(index);
    if (
      key?.startsWith(examKeyPrefix) ||
      key?.startsWith(guestLessonPrefix) ||
      key?.startsWith(qualificationProgressPrefix) ||
      key?.startsWith(lessonRecordPrefix) ||
      key?.startsWith(`${appliedSlidePrefix}guest.`) ||
      key?.startsWith(`${appliedSlidePrefix}service.guest.`) ||
      key?.startsWith(guestPracticeDraftPrefix)
    )
      keys.push(key);
  }
  for (const key of keys) localStorage.removeItem(key);
  if (keys.some((key) => localStorage.getItem(key) !== null)) {
    throw new Error('学習データの削除を確認できませんでした。');
  }
  clearGuestLearningMemory();
}
