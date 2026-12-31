import { localePath, type Locale } from '../../locales';
import { usePreferences } from '../../preferences';

export function DashboardPendingNotices({
  locale,
  pending,
  unreadable,
  dirty,
}: {
  locale: Locale;
  pending: boolean;
  unreadable?: boolean;
  dirty: boolean;
}) {
  const { t } = usePreferences();
  return (
    <>
      {pending && (
        <p className="notice" role="status">
          {t('dashboardPending')}{' '}
          <a href={localePath(locale, 'study/fundamentals')}>{t('dashboardPendingReview')}</a>
        </p>
      )}
      {unreadable && (
        <p className="notice" role="alert">
          {t('dashboardPendingReadFailed')}
        </p>
      )}
      {dirty && (
        <p className="notice" role="status">
          {t('dashboardUnsaved')}
        </p>
      )}
    </>
  );
}
