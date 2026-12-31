import { useState } from 'react';
import type { DeliveryUnitAsset } from '../delivery/artifactTypes';
import type { LessonRoute } from '../delivery/navigation';
import type { LessonStep } from '../delivery/slideTypes';
import type { LessonSnapshot } from '../state/types';
import { stepQuestionPresentation } from './lesson-presentation';
import { useRecoveredCompatibleSelection } from './useCompatibleSelections';

export function useLessonStepSelection(
  asset: DeliveryUnitAsset,
  snapshot: LessonSnapshot,
  step: LessonStep,
  route: LessonRoute,
  compatibleSelections?: Readonly<Record<string, readonly string[]>> | false,
) {
  const { activeFinalSessionId } = snapshot.progress;
  const active = snapshot.sessions.find((session) => session.sessionId === activeFinalSessionId);
  const presentationPosition = route.stage === 'final' && route.position ? route.position - 1 : -1;
  const session = active?.sessionId;
  const questionPresentation = stepQuestionPresentation(asset, step, session, presentationPosition);
  const { presentedFinal, question } = questionPresentation;
  const [selected, setSelected] = useState<string[]>(
    active?.responses[String(presentedFinal?.canonicalPosition ?? -1)]?.selected ?? [],
  );
  const recoveredSelection = useRecoveredCompatibleSelection(
    question,
    compatibleSelections || undefined,
    selected,
    setSelected,
    compatibleSelections === false,
  );
  return { active, presentationPosition, presentedFinal, question, selected, recoveredSelection };
}
