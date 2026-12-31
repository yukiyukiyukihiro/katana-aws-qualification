import { useState } from 'react';
import { useContent } from '../useContent';
import { loadPlanContent } from './loadPlanContent';
import type { PlanContent } from './planData';
import { planSchedule, type Schedule } from './planSchedule';
import type { PlanToSave, SavedPlan } from './savedPlanCodec';
import { presentSavedSchedule } from './savedPlanPresentation';
import { initialStudyPlanDraft } from './studyPlanInitialDraft';
import { useRestoreSavedPlanCalendarReturn } from './useRestoreSavedPlanCalendarReturn';
import type { StudyPlanDraft } from './StudyPlanForm';
import type { useSavedLearningPlans } from './useSavedLearningPlans';
import { usePreferences } from '../preferences';

type View =
  | { status: 'initial' | 'loading' | 'failed' }
  | {
      status: 'ready';
      name: string;
      content: PlanContent;
      schedule: Schedule;
      revision: number | null;
      saved?: SavedPlan;
    };

export function useStudyPlanWorkspace(model: ReturnType<typeof useSavedLearningPlans>) {
  const { locale, t } = usePreferences();
  const { content } = useContent();
  const [draft, setDraft] = useState(initialStudyPlanDraft);
  const [view, setView] = useState<View>({ status: 'initial' });
  const loading = view.status === 'loading';
  const busy = loading || model.notice === 'saving';
  const labels = {
    review: t('learningPlanReviewActivity'),
    mock: t('milestoneKindMockExam'),
    unavailable: t('learningPlanActivityUnavailable'),
  };

  async function prepare(next: StudyPlanDraft, saved?: SavedPlan): Promise<boolean> {
    if (!next.certificationId || busy) return false;
    const { startOn, certificationId, options } = next;
    setDraft(next);
    setView({ status: 'loading' });
    try {
      const planContent = await loadPlanContent(certificationId, locale, labels);
      const schedule = saved
        ? presentSavedSchedule(saved, locale, labels)
        : planSchedule(planContent.activities, {
            startOn,
            weeklyMinutes: Number(options.hours) * 60,
            deadline: options.deadline || undefined,
            freeWeekdays: options.freeWeekdays,
            daysOff: options.daysOff,
          });
      const name = content.certifications[certificationId]?.name ?? certificationId.toUpperCase();
      const revision =
        saved?.revision ??
        model.plans.find((plan) => plan.certificationId === certificationId)?.revision ??
        null;
      setView({ status: 'ready', name, content: planContent, schedule, revision, saved });
      return true;
    } catch {
      setView({ status: 'failed' });
      return false;
    }
  }

  const calendarPlanChanged = useRestoreSavedPlanCalendarReturn({
    accountId: model.memberId,
    busy,
    notice: model.notice,
    plans: model.plans,
    prepare,
  });

  async function persist(plan: PlanToSave) {
    if (view.status !== 'ready') return;
    const saved = await model.save(plan, view.revision);
    if (!saved) return;
    setView({
      ...view,
      saved,
      revision: saved.revision,
      schedule: presentSavedSchedule(saved, locale, labels),
    });
  }

  function changeDraft(value: StudyPlanDraft) {
    setDraft(value);
    setView({ status: 'initial' });
  }
  function reload() {
    if (model.notice === 'conflict') changeDraft(initialStudyPlanDraft());
    model.reload();
  }
  return { draft, view, busy, loading, prepare, calendarPlanChanged, persist, changeDraft, reload };
}
