import type { DashboardViewProps } from './viewTypes';
import type { Message } from '../messages';

export function DashboardSettingsLoading({
  status,
  title,
  storageControl,
  retry,
  t,
}: {
  status: 'loading' | 'error';
  title: string;
  storageControl?: DashboardViewProps['storageControl'];
  retry(): void;
  t(key: Message): string;
}) {
  const failed = status === 'error';
  return (
    <main id="main" className="shell account-page">
      <h1>{title}</h1>
      {storageControl}
      <p role={failed ? 'alert' : 'status'}>{t(failed ? 'dashboardError' : 'accountLoading')}</p>
      {failed && (
        <button type="button" onClick={retry}>
          {t('progressRetry')}
        </button>
      )}
    </main>
  );
}
