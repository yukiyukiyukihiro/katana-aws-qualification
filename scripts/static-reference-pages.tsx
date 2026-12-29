import { renderToStaticMarkup } from 'react-dom/server';
import type { SiteContent } from '../src/contentTypes.ts';
import { termAnchor } from '../src/glossaryAnchor.ts';
import type { Locale } from '../src/locales.ts';
import { messages } from '../src/messages.ts';

type Insert = (locale: Locale, page: string, html: string) => Promise<void>;

export async function renderReferencePages(locale: Locale, site: SiteContent, insert: Insert) {
  const copy = messages[locale];
  await insert(
    locale,
    'glossary',
    renderToStaticMarkup(
      <main id="main" className="shell glossary-page">
        <h1>{copy.glossary}</h1>
        <p>{copy.glossaryIntro}</p>
        <dl lang={locale}>
          {site.glossary.map(({ term, expansion, definition }) => (
            <div key={term}>
              <dt lang="en" id={termAnchor(term)}>
                {term}
                {expansion && <span> {expansion}</span>}
              </dt>
              <dd>{definition}</dd>
            </div>
          ))}
        </dl>
      </main>,
    ),
  );
  await insert(
    locale,
    'privacy',
    renderToStaticMarkup(
      <main id="main" className="shell">
        <h1>{copy.privacy}</h1>
        <p>{copy.cookieDescription}</p>
        <p>{copy.analyticsScope}</p>
      </main>,
    ),
  );
}
