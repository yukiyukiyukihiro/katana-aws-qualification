import type { savedPlanAlignment } from '../../learningPlan/savedPlanAlignment';
import type { Message } from '../../messages';
import { DashboardPlanAction } from './DashboardPlanAction';
import type { dashboardRecommendation } from '../recommendation';

type Decision = ReturnType<typeof dashboardRecommendation>;
export function DashboardRecommendationAction({
  decision,
  planProgress,
  onRefresh,
  certification,
  t,
}: {
  decision: Decision;
  planProgress?: ReturnType<typeof savedPlanAlignment>;
  onRefresh(): void;
  certification(id: string): string;
  t(key: Message): string;
}) {
  if (planProgress?.recommendation) {
    const planned = planProgress.recommendation;
    return (
      <DashboardPlanAction
        planned={planned}
        deadline={
          planProgress.scheduleRisks.find(
            ({ certificationId }) => certificationId === planned.certificationId,
          )?.deadline
        }
        reviewHref={decision.kind === 'review' ? decision.followup.href : undefined}
      />
    );
  }
  switch (decision.kind) {
    case 'loading':
      return <p role="status">{t('accountLoading')}</p>;
    case 'unavailable':
      return (
        <>
          <p role="status">{t('dashboardRecommendationUnavailable')}</p>
          <div className="dashboard-action-links">
            <button type="button" className="primary" onClick={onRefresh}>
              {t('progressRetry')}
            </button>
            <a className="dashboard-secondary-action" href={decision.href}>
              {t('learnFundamentals')}
            </a>
          </div>
        </>
      );
    case 'review':
      return (
        <>
          <p>{decision.followup.title ?? certification(decision.followup.certificationId ?? '')}</p>
          <a className="primary" href={decision.followup.href}>
            {t('review')}
          </a>
        </>
      );
    case 'resume':
      return (
        <>
          <p>{decision.title}</p>
          <a className="primary" href={decision.href}>
            {t('dashboardRecommendationResume')}
          </a>
        </>
      );
    case 'fundamentals':
    case 'applied':
      return (
        <a className="primary" href={decision.href}>
          {t(
            decision.kind === 'fundamentals'
              ? 'dashboardRecommendationStart'
              : 'dashboardRecommendationApplied',
          )}
        </a>
      );
  }
}
