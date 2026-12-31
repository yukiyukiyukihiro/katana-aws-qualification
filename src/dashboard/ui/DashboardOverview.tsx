import { usePreferences } from '../../preferences';
import type { DashboardViewProps } from '../viewTypes';
import { DashboardOverviewCharts } from './DashboardOverviewCharts';
import './dashboard-overview.css';

export function DashboardOverview({
  recommendation,
  lessons,
}: Pick<DashboardViewProps, 'recommendation' | 'lessons'>) {
  const { t } = usePreferences();
  return (
    <section className="dashboard-overview" aria-labelledby="dashboard-overview-title">
      <h2 id="dashboard-overview-title">{t('dashboardOverviewTitle')}</h2>
      {recommendation.status === 'loading' && <p role="status">{t('dashboardLoading')}</p>}
      {recommendation.status === 'error' && (
        <div className="dashboard-overview-error">
          <p role="status">{t('dashboardError')}</p>
          <button type="button" onClick={recommendation.retry}>
            {t('progressRetry')}
          </button>
        </div>
      )}
      {recommendation.status === 'ready' && (
        <>
          {recommendation.excludedRecords > 0 && (
            <p className="dashboard-overview-note">{t('dashboardOverviewPartial')}</p>
          )}
          {recommendation.summary.total.answered > 0 ? (
            <DashboardOverviewCharts summary={recommendation.summary} lessons={lessons} />
          ) : (
            <p className="dashboard-overview-note">{t('dashboardOverviewEmpty')}</p>
          )}
        </>
      )}
    </section>
  );
}
