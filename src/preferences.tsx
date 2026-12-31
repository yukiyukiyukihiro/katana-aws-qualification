import { createContext, type ReactNode, useContext } from 'react';
import { dictionaryFor, useDictionary } from '#locale-dictionary';
import localeNames from './locale-names.json' with { type: 'json' };
import { type Locale, locales } from './locales';
import { formatQuantityMessage } from './locales/quantity';
import type { Message } from './messages';
import { useSitePreferences } from './sitePreferences/context';
import type { SitePreferences } from './sitePreferences/repository';
import { useSiteTheme } from './sitePreferences/useTheme';
import { useLocaleNavigation } from './useLocaleNavigation';

declare const __KAQ_LOAD_ERRORS__: Readonly<Record<Locale, string>>;

type Translation = (key: Message, values?: Record<string, string | number>) => string;
const Preferences = createContext<{
  locale: Locale;
  t: Translation;
  changeLocale: (locale: Locale) => void;
  theme: 'light' | 'dark';
  themeChoice: SitePreferences['theme'];
  changeTheme(theme: SitePreferences['theme']): void;
}>({
  locale: 'en',
  t: (key) => dictionaryFor('en')[key],
  changeLocale() {},
  theme: 'light',
  themeChoice: null,
  changeTheme() {},
});

export function PreferencesProvider({ children }: { children: ReactNode }) {
  const theme = useSiteTheme();
  const { locale, changeLocale, failed } = useLocaleNavigation();
  const dictionary = useDictionary(locale);
  if (!dictionary) {
    return (
      <main className="shell" role="alert">
        <button type="button" onClick={() => location.reload()}>
          {__KAQ_LOAD_ERRORS__[locale]}
        </button>
      </main>
    );
  }
  const t: Translation = (key, values = {}) => {
    return formatQuantityMessage(locale, key, dictionary[key], values).replace(
      /\{(\w+)\}/g,
      (match, name: string) => (Object.hasOwn(values, name) ? String(values[name]) : match),
    );
  };

  return (
    <Preferences.Provider value={{ locale, changeLocale, t, ...theme }}>
      {failed && <p role="alert">{t('accountActionFailed')}</p>}
      {children}
    </Preferences.Provider>
  );
}

export function usePreferences() {
  const preferences = useContext(Preferences);
  useDictionary(preferences.locale);
  return preferences;
}

export function SiteControls() {
  const { locale, changeLocale, t, theme, changeTheme } = usePreferences();
  const site = useSitePreferences();

  return (
    <div className="site-controls">
      <label className="sr-only" htmlFor="site-locale">
        {t('language')}
      </label>
      <select
        id="site-locale"
        value={locale}
        disabled={site.disabled}
        onChange={(event) => {
          const selected = locales.find((candidate) => candidate === event.currentTarget.value);
          if (selected) changeLocale(selected);
        }}
      >
        {locales.map((value) => (
          <option key={value} value={value} lang={value}>
            {localeNames[value]}
          </option>
        ))}
      </select>
      <button
        type="button"
        aria-label={t('darkMode')}
        title={t('darkMode')}
        aria-pressed={theme === 'dark'}
        disabled={site.disabled}
        aria-busy={site.notice === 'saving'}
        onClick={() => changeTheme(theme === 'dark' ? 'light' : 'dark')}
      >
        {theme === 'dark' ? '☾' : '☀'}
      </button>
    </div>
  );
}
