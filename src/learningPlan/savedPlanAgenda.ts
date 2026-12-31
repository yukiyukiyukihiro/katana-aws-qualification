import type { Locale } from '../locales';
import { dictionaryFor } from '#locale-dictionary';
import type { MilestoneRow } from '../milestones/types';
import { presentSavedPlanItem } from './presentPlanActivity';
import type { SavedPlan } from './savedPlanCodec';

export function savedPlanAgendaRows(plans: readonly SavedPlan[], locale: Locale): MilestoneRow[] {
  const t = dictionaryFor(locale);
  const labels = {
    review: t.learningPlanReviewActivity,
    mock: t.milestoneKindMockExam,
    unavailable: t.learningPlanActivityUnavailable,
  };
  return plans
    .filter(({ status }) => status === 'active')
    .flatMap((plan) =>
      plan.items.map((item) => {
        const entry = presentSavedPlanItem(locale, plan.certificationId, item, labels);
        return {
          id: `plan:${plan.certificationId}:${item.id}`,
          certificationId: plan.certificationId,
          kind: item.kind === 'mock' ? 'mock_exam' : 'study',
          title: entry.title,
          plannedOn: item.date,
          plannedAt: null,
          completed: false,
          revision: plan.revision,
          planHref: entry.href,
        };
      }),
    );
}
