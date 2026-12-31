import type { ReactNode } from 'react';
import { localePath, type Locale } from '../../locales';
import { usePreferences } from '../../preferences';

export function DashboardHeading({
  locale,
  owner,
  consented,
}: {
  locale: Locale;
  owner: 'guest' | 'member';
  consented: boolean;
}) {
  const { t } = usePreferences();
  return (
    <header className="dashboard-heading">
      <h1>{t('dashboardTitle')}</h1>
      <div className="dashboard-identity-row">
        <p className="dashboard-source">
          {owner === 'member' ? t('progressAccountSource') : t('progressGuestSource')}
        </p>
        {owner === 'guest' && !consented && (
          <a href={localePath(locale, 'login')}>{t('accountCreateCta')}</a>
        )}
      </div>
    </header>
  );
}

export function DashboardConsentNotice({
  locale,
  storageControl,
  onConsent,
}: {
  locale: Locale;
  storageControl?: ReactNode;
  onConsent(): void;
}) {
  const { t } = usePreferences();
  return (
    <section className="notice dashboard-consent">
      <p>{t('dashboardConsent')}</p>
      {!storageControl && (
        <button type="button" onClick={onConsent}>
          {t('progressStorageAllow')}
        </button>
      )}
      <div className="dashboard-action-links">
        <a className="primary" href={localePath(locale, 'study/fundamentals')}>
          {t('dashboardRecommendationStart')}
        </a>
        <a className="dashboard-secondary-action" href={localePath(locale, 'dashboard/plan')}>
          {t('learningPlanTitle')}
        </a>
      </div>
    </section>
  );
}
export function DashboardAccountPitch({ locale }: { locale: Locale }) {
  const { t } = usePreferences();
  return (
    <aside className="card dashboard-account-pitch">
      <div>
        <p className="eyebrow">{t('accountBenefitsEyebrow')}</p>
        <h2>{t('accountBenefitsTitle')}</h2>
        <p>{t('accountBenefitSync')}</p>
      </div>
      <a className="primary" href={localePath(locale, 'login')}>
        {t('accountCreateCta')}
      </a>
    </aside>
  );
}
