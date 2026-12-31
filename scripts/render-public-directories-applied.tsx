import { readFile } from 'node:fs/promises';
import { renderToStaticMarkup } from 'react-dom/server';
import AppliedPages from '../src/applied/AppliedPages.tsx';
import { appliedIndexPage, appliedPageMetadata, appliedStudyPages } from '../src/applied/routes.ts';
import { appliedServiceLesson, serviceLessonPages } from '../src/applied/serviceLessons/routes.ts';
import type { ServiceLesson } from '../src/applied/serviceLessons/types.ts';
import type { Locale } from '../src/locales.ts';

export async function renderApplied(
  locale: Locale,
  insert: (locale: Locale, page: string, content: string) => Promise<void>,
) {
  for (const page of appliedStudyPages) {
    const metadata = appliedPageMetadata(locale, page);
    await insert(
      locale,
      page,
      page === appliedIndexPage
        ? renderToStaticMarkup(<AppliedPages page={page} locale={locale} />)
        : renderToStaticMarkup(
            <main id="main" className="shell applied-case">
              <article className="applied-case-article">
                <h1>{metadata?.title}</h1>
                <p>{metadata?.description}</p>
              </article>
            </main>,
          ),
    );
  }
  for (const page of serviceLessonPages) {
    const service = appliedServiceLesson(locale, page);
    if (!service) throw new Error(`Missing applied service entry: ${locale}/${page}`);
    const lesson = JSON.parse(
      await readFile(`src/applied/serviceLessons/content/${service.id}/${locale}.json`, 'utf8'),
    ) as ServiceLesson;
    await insert(
      locale,
      page,
      renderToStaticMarkup(
        <main id="main" className="shell applied-case">
          <article className="applied-case-article">
            <h1>{lesson.title}</h1>
            <p>{lesson.objective}</p>
          </article>
        </main>,
      ),
    );
  }
}
