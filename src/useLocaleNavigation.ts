import { useEffect, useLayoutEffect, useState } from 'react';
import { useDictionary } from '#locale-dictionary';
import { type Locale, localeForPath, localePath } from './locales';
import { routeAt } from './routes';
import { guestLocaleKey, writeGuestPreference } from './sitePreferences/browserStorage';
import { useSitePreferences } from './sitePreferences/context';

const currentLocale = () => routeAt(location.pathname)?.locale ?? localeForPath(location.pathname);

type Request = { next: Locale; save: boolean };

export function useLocaleNavigation() {
  const site = useSitePreferences();
  const [locale, setLocale] = useState(currentLocale);
  const [request, setRequest] = useState<Request>();
  const dictionary = useDictionary(request?.next ?? locale, request);

  useEffect(() => {
    const onPopState = () => {
      setRequest(undefined);
      setLocale(currentLocale());
    };
    window.addEventListener('popstate', onPopState);
    return () => window.removeEventListener('popstate', onPopState);
  }, []);
  useEffect(() => {
    document.documentElement.lang = locale;
  }, [locale]);

  useEffect(() => {
    const preferred = site.values.locale;
    if (
      site.kind === 'member' &&
      !site.loading &&
      preferred &&
      preferred !== locale &&
      routeAt(location.pathname)?.page === 'dashboard'
    )
      setRequest({ next: preferred, save: false });
  }, [site.kind, site.loading, site.values.locale, locale]);

  // 辞書の取得に失敗しても演習の入力を残せるよう、履歴と保存設定は成功後にだけ更新する。
  useLayoutEffect(() => {
    if (!request || !dictionary) return;
    setRequest(undefined);
    const { next, save } = request;
    if (next !== locale) {
      const path = localePath(next, routeAt(location.pathname)?.page);
      const localizedPath = routeAt(path)
        ? path + location.search + location.hash
        : localePath(next, 'study/questions');
      history.pushState(null, '', localizedPath);
      setLocale(next);
    }
    if (!save || site.disabled) return;
    if (site.kind === 'member') site.save({ ...site.values, locale: next });
    else if (site.kind === 'guest') writeGuestPreference(guestLocaleKey, next);
  }, [dictionary, request, locale, site]);

  function changeLocale(next: Locale) {
    if (!site.disabled) setRequest({ next, save: true });
  }
  return { locale, changeLocale, failed: Boolean(request && !dictionary) };
}
