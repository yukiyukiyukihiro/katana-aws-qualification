import { useEffect, useMemo, useState } from 'react';
import { usePreferences } from '../../preferences';
import type { Question } from '../../questions';
import { QuestionTranslationNotice } from '../../QuestionTranslationNotice';
import { createLocalizedQuestionResolver } from '../../progress/questionCatalog';
import { useDashboardDisplayLabels } from '../displayLabels';
import { dashboardCourseLink, dashboardLessonLink } from '../learningLinks';
import type { DashboardWidget } from '../preferenceTypes';
import type { DashboardReview } from '../summaryTypes';
import type { DashboardLessonData } from '../viewTypes';
import { dashboardChartPageSize, useDashboardDensity } from './DashboardDensity';
import { reviewIdentity as identity, ReviewTable } from './ReviewTable';
import { DashboardPagePicker } from './PagePicker';
import { ValueBars } from './ValueBars';

type ReviewQuestion = Pick<Question, 'title' | 'categoryLabel' | 'versionLabel' | 'locale'>;

export function ReviewPanel({
  widget,
  review,
  timezone,
  lessons,
}: {
  widget: DashboardWidget;
  review: readonly DashboardReview[];
  timezone: string;
  lessons: readonly DashboardLessonData[];
}) {
  const { locale, t } = usePreferences();
  const display = useDashboardDisplayLabels(lessons);
  const resolve = useMemo(() => createLocalizedQuestionResolver(locale), [locale]);
  const [requested, setRequested] = useState(0);
  const [retry, setRetry] = useState(0);
  const [metadata, setMetadata] = useState<{
    locale: string;
    scope: object;
    questions: Map<string, ReviewQuestion>;
    failed: boolean;
  } | null>(null);
  const density = useDashboardDensity();
  const size = widget.chart === 'bar' && density !== 'full' ? dashboardChartPageSize(density) : 10;
  const pages = Math.max(1, Math.ceil(review.length / size));
  const page = Math.min(requested, pages - 1);
  const scope = useMemo(
    () => ({ rows: review.slice(page * size, (page + 1) * size), retry }),
    [review, page, retry, size],
  );
  useEffect(() => {
    let active = true;
    const queue = [...scope.rows];
    const questions = new Map<string, ReviewQuestion>();
    let failed = false;
    const worker = async () => {
      while (queue.length) {
        const row = queue.shift();
        if (!row) return;
        try {
          const result = await resolve(row.questionId, row.questionRevision);
          if (
            result &&
            result.certificationId === row.certificationId &&
            result.question.version === row.sourceVersion
          )
            questions.set(identity(row), result.question);
        } catch {
          failed = true;
        }
      }
    };
    void Promise.all(Array.from({ length: Math.min(4, queue.length) }, worker)).then(() => {
      if (active) setMetadata({ locale, scope, questions, failed });
    });
    return () => {
      active = false;
    };
  }, [locale, resolve, scope]);
  const question = (row: DashboardReview) =>
    metadata?.locale === locale && metadata.scope === scope
      ? metadata.questions.get(identity(row))
      : undefined;
  const title = (row: DashboardReview) => question(row)?.title ?? display.category(row.category);
  const category = (row: DashboardReview) =>
    question(row)?.categoryLabel ?? display.category(row.category);
  const revision = (row: DashboardReview) =>
    question(row)?.versionLabel ?? display.revision(row.sourceVersion, row.questionRevision);
  return (
    <div className="dashboard-viz">
      <QuestionTranslationNotice
        sourceLocales={scope.rows.map(question).flatMap((item) => (item?.locale ? [item.locale] : []))}
      />
      {metadata?.locale === locale && metadata.scope === scope && metadata.failed && (
        <div>
          <p role="alert">{t('dashboardError')}</p>
          <button type="button" onClick={() => setRetry((value) => value + 1)}>
            {t('progressRetry')}
          </button>
        </div>
      )}
      {widget.chart === 'bar' && (
        <ValueBars
          paginate={false}
          points={scope.rows.map((row) => ({
            id: identity(row),
            label: title(row),
            value: row.incorrectCount,
            correct: 0,
            incorrect: row.incorrectCount,
          }))}
          label={t('dashboardMetricIncorrect')}
          format={(value) => String(value ?? 0)}
        />
      )}
      <ReviewTable
        rows={scope.rows}
        primary={widget.chart === 'table'}
        timezone={timezone}
        title={title}
        category={category}
        revision={revision}
        language={(row) => question(row)?.locale}
        hrefFor={(row) =>
          row.unitId === null
            ? dashboardCourseLink(row.certificationId, locale, 'review')
            : dashboardLessonLink(row.unitId, row.contentVersion, lessons, locale)
        }
      />
      <DashboardPagePicker
        chart={widget.chart === 'bar'}
        page={page}
        pages={pages}
        onChange={setRequested}
      />
    </div>
  );
}
