import { AccountBenefits } from './auth/AccountBenefits';
import { CertificationDirectory } from './CertificationDirectory';
import { CourseGuideLinks } from './CourseGuideLinks';
import { localePath } from './locales';
import { PageIntro } from './PageIntro';
import { usePreferences } from './preferences';
import { StudyEntryCards } from './StudyEntryCards';
import { useContent } from './useContent';

export function NotFound() {
  const { locale, t } = usePreferences();
  return (
    <main id="main" className="shell">
      <h1>{t('pageNotFound')}</h1>
      <a href={localePath(locale)}>{t('siteName')}</a>
    </main>
  );
}

export { LandingPage as Home } from './LandingPage';

export function StudyPaths() {
  const { content } = useContent();
  const { locale, t } = usePreferences();
  return (
    <main id="main" className="shell">
      <PageIntro>
        <div className="intro">
          <h1>{t('study')}</h1>
          <p>{t('studyPathsIntro')}</p>
        </div>
      </PageIntro>
      <StudyEntryCards locale={locale} />
      <CourseGuideLinks locale={locale} names={content.certifications} />
      <AccountBenefits context="study" showAction />
    </main>
  );
}

export function StudyDirectory({ mode }: { mode: 'study' | 'exam' }) {
  const { t } = usePreferences();
  return (
    <main id="main" className="shell study-directory">
      <PageIntro>
        <div className="intro">
          <h1>{t(mode === 'exam' ? 'exam' : 'qualificationStudy')}</h1>
          <p>{t(mode === 'exam' ? 'mockStudyEntry' : 'qualificationStudyEntry')}</p>
        </div>
      </PageIntro>
      <CertificationDirectory mode={mode} />
    </main>
  );
}
