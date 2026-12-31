import { type Dispatch, type SetStateAction, useEffect, useRef } from 'react';
import type { PracticeSession } from './practiceSession';
import {
  practiceDraftKey,
  readPracticeDraft,
  removePracticeDraft,
  writePracticeDraft,
} from './practiceSessionDraft';
import type { ProgressOwner } from './progress/types';
import type { Question } from './questions';

export function usePracticeSessionDraft(
  owner: ProgressOwner | undefined,
  certificationId: string,
  mode: 'study' | 'review',
  questions: Question[],
  session: PracticeSession | undefined,
  setSession: Dispatch<SetStateAction<PracticeSession | undefined>>,
  enabled = true,
) {
  const draftKey = practiceDraftKey(owner, certificationId, mode);
  const hydratedDraft = useRef<string | undefined>(undefined);
  const pendingHydration = useRef<string | undefined>(undefined);

  useEffect(() => {
    if (!enabled || !owner || !questions.length || !draftKey || hydratedDraft.current === draftKey)
      return;
    hydratedDraft.current = draftKey;
    pendingHydration.current = draftKey;
    setSession(readPracticeDraft(owner, certificationId, mode, questions));
  }, [certificationId, draftKey, enabled, mode, owner, questions, setSession]);

  useEffect(() => {
    if (!enabled || !owner || !draftKey || pendingHydration.current === draftKey) {
      if (pendingHydration.current === draftKey) pendingHydration.current = undefined;
      return;
    }
    if (session) writePracticeDraft(owner, certificationId, mode, session);
  }, [certificationId, draftKey, enabled, mode, owner, session]);

  return {
    clear: () => removePracticeDraft(owner, certificationId, mode),
  };
}
