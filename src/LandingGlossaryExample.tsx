import type { SiteContent } from './contentTypes';
import { localePath, type Locale } from './locales';
import { termAnchor } from './glossaryAnchor';

type Copy = { glossary: string; glossaryIntro: string };
type Props = { locale: Locale; content: SiteContent; copy: Copy };

export function LandingGlossaryExample({ locale, content, copy }: Props) {
  const entry = content.glossary.find((term) => term.term === 'IAM');
  if (!entry) throw new Error('Landing glossary example requires IAM');
  return (
    <section className="landing-glossary-example" aria-labelledby="landing-glossary-example-title">
      <div className="landing-section-heading">
        <span className="landing-kicker" aria-hidden="true">
          {copy.glossary}
        </span>
        <h2 id="landing-glossary-example-title" lang="en">
          {entry.term}
          {entry.expansion && <span> · {entry.expansion}</span>}
        </h2>
      </div>
      <div className="landing-concept-copy">
        <p>{entry.definition}</p>
      </div>
      <div className="landing-concept-uses">
        <p>{copy.glossaryIntro}</p>
        <a href={`${localePath(locale, 'glossary')}#${termAnchor(entry.term)}`}>{copy.glossary}</a>
      </div>
    </section>
  );
}
