import { practiceOwnerPrefix } from './learningStorage';
import { decodePracticeDraft, encodePracticeDraft } from './practiceDraftCodec';
import type { PracticeSession } from './practiceSession';
import { type BrowserStorage, canPersistGuestProgress } from './progress/guest';
import type { ProgressOwner } from './progress/types';
import type { Question } from './questions';

const practiceDraftTabKey = 'katana.practice-draft-tab.v1';

function tabId() {
  try {
    const existing = sessionStorage.getItem(practiceDraftTabKey);
    if (existing) return existing;
    const created = crypto.randomUUID();
    sessionStorage.setItem(practiceDraftTabKey, created);
    return created;
  } catch {
    return 'shared';
  }
}

function storageKey(owner: ProgressOwner, certificationId: string, mode: 'study' | 'review') {
  return `${practiceOwnerPrefix(owner)}${certificationId}.${tabId()}.${mode}`;
}

export function practiceDraftKey(
  owner: ProgressOwner | undefined,
  certificationId: string,
  mode: 'study' | 'review',
) {
  return owner ? storageKey(owner, certificationId, mode) : undefined;
}

function consented(owner: ProgressOwner) {
  try {
    return owner.kind === 'member' || canPersistGuestProgress(localStorage);
  } catch {
    return false;
  }
}

function readRaw(key: string) {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
}

function removeRaw(key: string) {
  try {
    localStorage.removeItem(key);
  } catch {
    // 保存領域の制限で削除できなくても、学習操作は継続する。
  }
}

function removeMatching(prefix: string, storage: BrowserStorage) {
  if (!storage.key || storage.length === undefined) return;
  const keys = Array.from({ length: storage.length }, (_, index) => storage.key?.(index));
  for (const key of keys) if (key?.startsWith(prefix)) storage.removeItem(key);
}

export function readPracticeDraft(
  owner: ProgressOwner,
  certificationId: string,
  mode: 'study' | 'review',
  questions: Question[],
): PracticeSession | undefined {
  if (!consented(owner)) return undefined;
  const key = storageKey(owner, certificationId, mode);
  const raw = readRaw(key);
  if (raw === null) return undefined;
  try {
    const session = decodePracticeDraft(JSON.parse(raw), questions, mode);
    if (session) {
      // 旧版で保存されていた採点済みの結果は一度表示し、未送信の下書きには戻さない。
      if (session.answers?.[session.index]) removeRaw(key);
      return session;
    }
  } catch (error) {
    if (
      !(error instanceof SyntaxError) &&
      !(error instanceof Error && error.message === 'invalidQuestionData')
    )
      throw error;
  }
  removeRaw(key);
  return undefined;
}

export function writePracticeDraft(
  owner: ProgressOwner,
  certificationId: string,
  mode: 'study' | 'review',
  session: PracticeSession,
) {
  if (session.index >= session.questions.length || session.answers?.[session.index]) return;
  if (consented(owner))
    try {
      localStorage.setItem(storageKey(owner, certificationId, mode), encodePracticeDraft(session));
    } catch {
      // ドラフト保存の失敗は、回答や送信の失敗にはしない。
    }
}

export function removePracticeDraft(
  owner: ProgressOwner | undefined,
  certificationId: string,
  mode: 'study' | 'review',
) {
  if (owner) removeRaw(storageKey(owner, certificationId, mode));
}

export function removePracticeDrafts(owner: ProgressOwner | undefined, certificationId: string) {
  if (!owner) return;
  removePracticeDraft(owner, certificationId, 'study');
  removePracticeDraft(owner, certificationId, 'review');
  try {
    removeMatching(`${practiceOwnerPrefix(owner)}${certificationId}.`, localStorage);
  } catch {
    // 保存領域の制限で削除できなくても、学習操作は継続する。
  }
}

export function clearPracticeDraftsForOwner(owner: ProgressOwner, storage: BrowserStorage) {
  try {
    removeMatching(practiceOwnerPrefix(owner), storage);
  } catch (error) {
    // クラウドの初期化後に端末の保存制限で再度リセットを促さない。
    if (!(error instanceof DOMException && error.name === 'SecurityError')) throw error;
  }
}
