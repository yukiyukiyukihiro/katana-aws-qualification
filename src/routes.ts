import { appliedIndexPage, appliedSlidePages, appliedStudyPages } from './applied/routes.ts';
import { serviceLessonPages, serviceLessonSlidePages } from './applied/serviceLessons/routes.ts';
import { certifications, studyCourses } from './certifications.ts';
import { privateLessonPageNames, publicLessonPageNames } from './fundamentals/delivery/routePages.ts';
import { type Locale, localePath, locales } from './locales.ts';
import type { Message } from './messages.ts';
import { qualificationLearningPages, qualificationSlidePages } from './qualificationLearning/routes.ts';

export const publishedPages = [
  '',
  'study',
  'study/fundamentals',
  ...appliedStudyPages,
  ...serviceLessonPages,
  ...qualificationLearningPages,
  'study/questions',
  'study/exams',
  'assessment',
  'certifications',
  'certifications/overview',
  'glossary',
  'announcements',
  'privacy',
  'terms',
  ...certifications.map((cert) => `certifications/${cert.id}`),
  ...studyCourses.map(({ id }) => `study/${id}`),
  ...publicLessonPageNames,
];

const gatedAppliedPages = new Set([
  ...appliedStudyPages.filter((page) => page !== appliedIndexPage),
  ...serviceLessonPages,
]);
// モード付きの学習・模試URLを維持し、同じ資格解説を表示する入口だけを統合する。
const certificationIds = new Set(certifications.map(({ id }) => id));
export const courseOverviews = studyCourses.map(({ id }) => ({
  id,
  page: certificationIds.has(id) ? `certifications/${id}` : `study/${id}`,
}));
const overviewAliases = new Map<string, string>(
  courseOverviews
    .filter(({ page }) => page.startsWith('certifications/'))
    .map(({ id, page }) => [`study/${id}`, page] as const),
);

export function canonicalPage(page: string) {
  return overviewAliases.get(page) ?? page;
}

export const searchIndexablePages = publishedPages.filter(
  (page) =>
    !overviewAliases.has(page) &&
    !publicLessonPageNames.includes(page) &&
    !qualificationLearningPages.includes(page) &&
    !['study/questions', 'study/exams', 'assessment'].includes(page) &&
    !gatedAppliedPages.has(page),
);

export const publicOverviewPages = new Set([
  '',
  'study',
  'study/fundamentals',
  appliedIndexPage,
  'certifications',
  'certifications/overview',
  'glossary',
  'announcements',
  ...studyCourses.map(({ id }) => `study/${id}`),
  ...studyCourses.map(({ id }) => `certifications/${id}`),
]);

export function hasInteractiveMode(search: string) {
  return new URLSearchParams(search).has('mode');
}

export const accountTitle: Record<string, Message> = {
  login: 'accountSignIn',
  'auth/callback': 'accountLoading',
  dashboard: 'accountDashboard',
  'dashboard/plan': 'learningPlanTitle',
  'account/settings': 'accountSettings',
};
export const accountPages = Object.keys(accountTitle);
export const privateLessonPages = [
  ...privateLessonPageNames,
  ...appliedSlidePages,
  ...serviceLessonSlidePages,
  ...qualificationSlidePages,
];

export function publishedLocalesFor(_page: string): readonly Locale[] {
  return locales;
}

const routes = new Map<string, { locale: Locale; page: string }>();
for (const locale of locales) {
  for (const page of [...publishedPages, ...accountPages, ...privateLessonPages]) {
    if (publishedLocalesFor(page).includes(locale))
      routes.set(localePath(locale, page), { locale, page });
  }
}

export function routeAt(path: string) {
  if (!path.startsWith('/')) return undefined;
  return routes.get(path.endsWith('/') ? path : `${path}/`);
}
