import { lazy, Suspense } from 'react';
import { usePreferences } from './preferences';
import type { qualificationLearningRoute } from './qualificationLearning/routes';
import { accountPages } from './routes';
import { Home, StudyDirectory, StudyPaths } from './SitePages';
import { useContent } from './useContent';
import { AnalyticsSettings } from './AnalyticsSettings';
import { AnnouncementsPage } from './announcements/Announcements';
import { AccountPrivacy } from './auth/AccountPrivacy';
import { AuthCallback } from './auth/AuthCallback';
import { studyCourses } from './certifications';
import { localePath } from './locales';
import { GuestStorageSettings, ProgressGate } from './progress/ProgressGate';

const GlossaryPage = lazy(() => import('./GlossaryPage').then((m) => ({ default: m.GlossaryPage })));
const AccountPages = lazy(() =>
  import('./auth/AccountPages').then((m) => ({ default: m.AccountPages })),
);
const CourseApp = lazy(() => import('./CourseApp').then((m) => ({ default: m.CourseApp })));
const Roadmap = lazy(() => import('./Roadmap').then((m) => ({ default: m.Roadmap })));
const CertificationOverview = lazy(() =>
  import('./CertificationOverview').then((m) => ({ default: m.CertificationOverview })),
);
const CertificationPages = lazy(() =>
  import('./CertificationPages').then((m) => ({ default: m.CertificationPages })),
);
const AppliedPages = lazy(() => import('./applied/AppliedPages'));
const QualificationLearningScreen = lazy(() => import('./qualificationLearning/LearningScreen'));

type LearningRoute = ReturnType<typeof qualificationLearningRoute>;
export function SlideScreen({
  slideArticle,
  qualificationLearning,
  requestedStep,
}: {
  slideArticle?: string;
  qualificationLearning: LearningRoute;
  requestedStep?: string;
}) {
  const { locale } = usePreferences();
  return (
    <Suspense fallback={<main id="main" className="shell" />}>
      {slideArticle ? (
        <AppliedPages page={slideArticle} locale={locale} slides requestedStep={requestedStep} />
      ) : qualificationLearning ? (
        <QualificationLearningScreen
          route={qualificationLearning}
          locale={locale}
          requestedStep={requestedStep}
        />
      ) : null}
    </Suspense>
  );
}

export function SiteScreen({
  page,
  currentUrl,
  qualificationLearning,
}: {
  page: string;
  currentUrl: URL;
  qualificationLearning: LearningRoute;
}) {
  const { t, locale } = usePreferences();
  const { content } = useContent();
  const [section, courseId] = page.split('/');
  const selected = section === 'study' ? studyCourses.find((cert) => cert.id === courseId) : undefined;
  return section === 'auth' ? (
    <AuthCallback />
  ) : accountPages.includes(page) ? (
    <AccountPages page={page} hash={currentUrl.hash} />
  ) : qualificationLearning ? (
    <QualificationLearningScreen route={qualificationLearning} locale={locale} />
  ) : selected?.course && !currentUrl.searchParams.has('mode') ? (
    <CertificationPages id={courseId} />
  ) : selected?.course ? (
    <ProgressGate>
      <CourseApp
        key={selected.id}
        id={selected.id}
        name={content.certifications[selected.id]?.name ?? t('loadContentError')}
        course={selected.course}
      />
    </ProgressGate>
  ) : section === 'study' && courseId === 'applied' ? (
    <AppliedPages page={page} locale={locale} interactive />
  ) : section === 'study' && (courseId === 'questions' || courseId === 'exams') ? (
    <StudyDirectory mode={courseId === 'exams' ? 'exam' : 'study'} />
  ) : section === 'study' ? (
    <StudyPaths />
  ) : page === 'certifications/overview' ? (
    <CertificationOverview />
  ) : section === 'certifications' ? (
    <CertificationPages id={courseId} />
  ) : section === 'announcements' ? (
    <AnnouncementsPage />
  ) : section === 'glossary' ? (
    <GlossaryPage />
  ) : section === 'privacy' ? (
    <main className="shell" id="main">
      <h1>{t('privacy')}</h1>
      <AnalyticsSettings />
      <GuestStorageSettings />
      <AccountPrivacy />
    </main>
  ) : section === 'assessment' ? (
    <ProgressGate>
      <Roadmap onStudy={(id) => location.assign(localePath(locale, `study/${id}`))} />
    </ProgressGate>
  ) : (
    <Home />
  );
}
