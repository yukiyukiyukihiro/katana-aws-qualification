import type { SiteContent } from './contentTypes';
import { type Locale, localePath } from './locales.ts';
import { dictionaryFor } from '#locale-dictionary';
import { courseOverviews } from './routes.ts';

type Props = { locale: Locale; names: SiteContent['certifications'] };

export function CourseGuideLinks({ locale, names }: Props) {
  return (
    <details className="disclosure">
      <summary>{dictionaryFor(locale).certGuides}</summary>
      <ul>
        {courseOverviews.map(({ id, page }) => (
          <li key={id}>
            <a href={localePath(locale, page)}>
              {names[id].name} ({id.toUpperCase()})
            </a>
          </li>
        ))}
      </ul>
    </details>
  );
}
