import type { DashboardReview } from '../summaryTypes';
import { usePreferences } from '../../preferences';
import { DashboardDataTable } from './DataTable';

export const reviewIdentity = (row: DashboardReview) =>
  JSON.stringify([row.certificationId, row.questionId, row.questionRevision, row.sourceVersion]);

export function ReviewTable({
  rows,
  primary,
  timezone,
  title,
  category,
  revision,
  hrefFor,
  language,
}: {
  rows: readonly DashboardReview[];
  primary: boolean;
  timezone: string;
  title(row: DashboardReview): string;
  category(row: DashboardReview): string;
  revision(row: DashboardReview): string;
  hrefFor(row: DashboardReview): string | undefined;
  language(row: DashboardReview): string | undefined;
}) {
  const { locale, t } = usePreferences();
  const date = new Intl.DateTimeFormat(locale, {
    dateStyle: 'medium',
    timeStyle: 'short',
    timeZone: timezone,
  });
  return (
    <DashboardDataTable
      primary={primary}
      keepInCompact
      caption={t('dashboardWidgetReviews')}
      columns={[
        { id: 'title', label: t('dashboardGroup') },
        { id: 'category', label: t('dashboardCategory') },
        { id: 'revision', label: t('dashboardRevision') },
        { id: 'wrong', label: t('dashboardMetricIncorrect'), numeric: true },
        { id: 'total', label: t('dashboardAnswers'), numeric: true },
        { id: 'latest', label: t('dashboardLastAnsweredAt') },
      ]}
      rows={rows.map((row) => {
        const href = hrefFor(row);
        return {
          id: reviewIdentity(row),
          cells: {
            title: (
              <span lang={language(row)}>{href ? <a href={href}>{title(row)}</a> : title(row)}</span>
            ),
            category: category(row),
            revision: revision(row),
            wrong: String(row.incorrectCount),
            total: String(row.answered),
            latest: date.format(new Date(row.latestAnsweredAt)),
          },
        };
      })}
    />
  );
}
