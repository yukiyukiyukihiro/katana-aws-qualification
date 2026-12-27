import type { Locale } from '../locales';
import { usePreferences } from '../preferences';
import { appliedSlideCopy } from './slideContent';

type Props = { status: 'loading' | 'error'; articleHref: string; locale: Locale };

export function SlideAccountStatus({ status, articleHref, locale }: Props) {
  const { t } = usePreferences();
  const failed = status === 'error';
  return (
    <main className="shell progress-status layout-stack" id="main">
      <p role={failed ? 'alert' : 'status'}>
        {t(failed ? 'progressAuthFailed' : 'progressAuthLoading')}
      </p>
      <a href={articleHref}>{appliedSlideCopy(locale).article}</a>
    </main>
  );
}
