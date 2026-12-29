import { Announcements } from './announcements/Announcements';
import { AccountBenefits } from './auth/AccountBenefits';
import { LandingAccount } from './LandingAccount';
import { LandingFaq } from './LandingFaq';
import { LandingPaths, LandingValues } from './LandingJourney';
import { LandingLocaleLinks } from './LandingLocaleLinks';
import { LandingConcept, LandingHero } from './LandingStory';
import { LandingGlossaryExample } from './LandingGlossaryExample';
import { PageIntro } from './PageIntro';
import { usePreferences } from './preferences';
import { SiteAd } from './SiteAd';
import { useContent } from './useContent';
import './landing.css';

export function LandingPage() {
  const { locale, t } = usePreferences();
  const { content } = useContent();
  return (
    <main id="main" className="landing">
      <PageIntro>
        <LandingHero />
        <div className="shell landing-announcements">
          <Announcements />
        </div>
      </PageIntro>
      <div className="shell layout-stack landing-content">
        <LandingConcept />
        <LandingValues />
        <LandingAccount />
        <LandingPaths />
        <LandingGlossaryExample
          locale={locale}
          content={content}
          copy={{ glossary: t('glossary'), glossaryIntro: t('glossaryIntro') }}
        />
        <SiteAd placement="inline" />
        <details className="landing-account disclosure">
          <summary>{t('accountPrivacyTitle')}</summary>
          <AccountBenefits context="home" />
        </details>
        <LandingFaq />
        <LandingLocaleLinks locale={locale} />
      </div>
    </main>
  );
}
