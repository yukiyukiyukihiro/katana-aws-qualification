import { expect, test } from 'bun:test';
import { certifications, studyCourses } from '../src/certifications';
import { localePath, locales } from '../src/locales';
import { messages } from '../src/messages';
import { pageTitle } from '../src/pageTitles';
import { canonicalPage, hasInteractiveMode, routeAt, searchIndexablePages } from '../src/routes';
import { sitemapEntry } from './sitemap-entry';

test('資格解説の重複だけをまとめ、操作用の学習経路を維持する', () => {
  const guides = new Set(certifications.map(({ id }) => id));
  for (const { id, name } of studyCourses) {
    const study = `study/${id}`;
    const target = guides.has(id) ? `certifications/${id}` : study;
    expect(canonicalPage(study)).toBe(target);
    expect(searchIndexablePages.includes(study)).toBe(!guides.has(id));
    expect(searchIndexablePages).toContain(target);
    expect(searchIndexablePages).not.toContain(`${study}/learn`);
    for (const locale of locales) {
      expect(routeAt(localePath(locale, study))).toEqual({ locale, page: study });
      expect(pageTitle(target, locale, name)).toBe(
        `${name} (${id.toUpperCase()}) | ${messages[locale].siteName}`,
      );
    }
  }
  for (const mode of ['study', 'exam', 'review']) expect(hasInteractiveMode(`?mode=${mode}`)).toBe(true);
  for (const page of ['study/questions', 'study/exams', 'assessment', 'dashboard', 'login']) {
    expect(searchIndexablePages).not.toContain(page);
  }
});

test('トップは検索用のタイトルを維持し、実更新日が不明なページに日付を付けない', () => {
  for (const locale of locales) {
    const copy = messages[locale];
    expect(pageTitle('', locale)).toBe(`${copy.landingSearchTitle} | ${copy.siteName}`);
  }
  expect(sitemapEntry('/ja/', '')).toContain('<lastmod>2026-12-29</lastmod>');
  expect(sitemapEntry('/ja/announcements/', 'announcements')).not.toContain('lastmod');
});
