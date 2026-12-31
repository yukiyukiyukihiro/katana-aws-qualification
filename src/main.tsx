import { lazy, Suspense } from 'react';
import { createRoot } from 'react-dom/client';
import { useAcceptedMemberHomeRedirect } from './terms/useAcceptedMemberHomeRedirect';
import './applied/applied-case.css';
import { appliedArticleForSlides } from './applied/routes';
import { CookieConsent, useCookieConsent } from './CookieConsent';
import { lessonRouteAt } from './fundamentals/delivery/navigation';
import { useLessonLocation } from './fundamentals/delivery/useLessonLocation';
import { usePreferences } from './preferences';
import { qualificationLearningRoute } from './qualificationLearning/routes';
import { hasInteractiveMode, publicOverviewPages, routeAt } from './routes';
import { SiteAdLayout } from './SiteAd';
import { SiteFooter } from './SiteFooter';
import { SiteHeader } from './SiteHeader';
import { NotFound } from './SitePages';
import { SiteScreen, SlideScreen } from './SiteScreens';
import { SiteProviders } from './SiteProviders';
import { SitePreferenceNotice } from './sitePreferences/Notice';
import { TermsEntry, TermsPage } from './terms/TermsEntry';
import { ContentProvider, useContent } from './useContent';
import { usePageTitle } from './usePageTitle';
import { useSiteAnalytics } from './useSiteAnalytics';
import './CertificationOverview.css';
import './style.css';

const LessonExperience = lazy(() =>
  import('./fundamentals/learner/LessonExperience').then((m) => ({ default: m.LessonExperience })),
);
const loading = <main id="main" className="shell" aria-busy="true" />;

const termsExempt = new Set(['terms', 'privacy', 'login', 'auth/callback']);

function App() {
  const { locale } = usePreferences();
  const { content } = useContent();
  const consent = useCookieConsent();
  const currentUrl = useLessonLocation();
  const route = routeAt(currentUrl.pathname);
  useAcceptedMemberHomeRedirect(route?.page ?? '', locale);
  const slideArticle = route ? appliedArticleForSlides(route.page) : undefined;
  const lesson = lessonRouteAt(currentUrl.pathname, currentUrl.search);
  useSiteAnalytics(currentUrl.pathname, consent.value === 'granted');
  usePageTitle(slideArticle ?? route?.page, locale, content.certifications, Boolean(lesson));
  if (!route) return <NotFound />;
  const qualificationLearning = qualificationLearningRoute(locale, route.page);
  const [section, courseId] = route.page.split('/');
  if (route.page === 'terms') {
    return (
      <>
        <TermsPage />
        <CookieConsent />
      </>
    );
  }
  if (slideArticle || qualificationLearning?.slides) {
    const requestedStep = currentUrl.searchParams.get('step') ?? undefined;
    return (
      <>
        <TermsEntry locale={locale}>
          <SlideScreen
            slideArticle={slideArticle}
            qualificationLearning={qualificationLearning}
            requestedStep={requestedStep}
          />
        </TermsEntry>
        <CookieConsent />
      </>
    );
  }
  if (section === 'study' && courseId === 'fundamentals') {
    const lessonContent = (
      <SiteAdLayout show={!lesson}>
        <Suspense fallback={loading}>
          <LessonExperience />
        </Suspense>
      </SiteAdLayout>
    );
    return (
      <>
        {!lesson && <SiteHeader section={section} subpage={courseId} />}
        {!lesson && <SitePreferenceNotice />}
        {lessonContent}
        {!lesson && <SiteFooter />}
        <CookieConsent />
      </>
    );
  }

  const contentAds =
    ['', 'glossary'].includes(section) ||
    section === 'assessment' ||
    route.page === 'dashboard' ||
    route.page === 'account/settings' ||
    section === 'certifications' ||
    ['study', 'study/questions', 'study/exams'].includes(route.page);

  const needsTerms =
    hasInteractiveMode(currentUrl.search) ||
    (!termsExempt.has(route.page) && !publicOverviewPages.has(route.page));
  const screen = (
    <SiteAdLayout show={contentAds} viewKey={currentUrl.pathname}>
      <Suspense fallback={loading}>
        <SiteScreen
          page={route.page}
          currentUrl={currentUrl}
          qualificationLearning={qualificationLearning}
        />
      </Suspense>
    </SiteAdLayout>
  );

  return (
    <>
      <SiteHeader section={section} subpage={courseId} />
      <SitePreferenceNotice />
      {needsTerms ? <TermsEntry locale={locale}>{screen}</TermsEntry> : screen}
      <SiteFooter />
      <CookieConsent />
    </>
  );
}

const root = document.getElementById('root');
if (!root) throw new Error('Application root missing');
createRoot(root).render(
  <Suspense fallback={loading}>
    <SiteProviders>
      <ContentProvider>
        <App />
      </ContentProvider>
    </SiteProviders>
  </Suspense>,
);
