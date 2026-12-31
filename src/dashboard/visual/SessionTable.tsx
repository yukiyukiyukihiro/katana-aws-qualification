import { usePreferences } from '../../preferences';
import type { DashboardStats } from '../statTypes';
import { dashboardMetricValue, formatDashboardValue } from './format';
import { DashboardDataTable } from './DataTable';

export type Session = {
  id: string;
  series: string;
  label: string;
  submittedAt: string | null;
  lastAnsweredAt: string | null;
  questionCount: number | null;
  stats: DashboardStats;
  allAnswers: DashboardStats;
  result: string;
};

export function SessionTable({
  sessions,
  primary,
  timezone,
  date,
}: {
  sessions: Session[];
  primary: boolean;
  timezone: string;
  date(value: string | null): string;
}) {
  const { locale, t } = usePreferences();
  const ratio = (stats: DashboardStats) =>
    `${stats.correct} / ${stats.answered} · ${formatDashboardValue(dashboardMetricValue(stats, 'accuracy'), 'accuracy', locale, t('dashboardNotMeasured'))}`;
  return (
    <DashboardDataTable
      primary={primary}
      keepInCompact={sessions.some((session) => session.submittedAt === null)}
      caption={`${t('dashboardWidgetExams')} · ${timezone}`}
      columns={[
        { id: 'label', label: t('dashboardGroup') },
        { id: 'submitted', label: t('dashboardSubmittedAt') },
        { id: 'answered', label: t('dashboardLastAnsweredAt') },
        { id: 'count', label: t('dashboardQuestionCount'), numeric: true },
        { id: 'scoped', label: t('dashboardScopedAnswers'), numeric: true },
        { id: 'full', label: t('dashboardFullExam'), numeric: true },
        { id: 'duration', label: t('dashboardMetricDuration'), numeric: true },
        { id: 'result', label: t('dashboardPassStatus') },
      ]}
      rows={sessions.map((session) => ({
        id: session.id,
        cells: {
          label: session.label,
          submitted: date(session.submittedAt),
          answered:
            session.lastAnsweredAt === null ? t('dashboardNotMeasured') : date(session.lastAnsweredAt),
          count:
            session.questionCount === null ? t('dashboardNotMeasured') : String(session.questionCount),
          scoped: ratio(session.stats),
          full: ratio(session.allAnswers),
          duration: formatDashboardValue(
            session.stats.durationMs,
            'durationMs',
            locale,
            t('dashboardNotMeasured'),
          ),
          result: session.result,
        },
      }))}
    />
  );
}
