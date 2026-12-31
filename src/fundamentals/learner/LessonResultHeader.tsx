import { usePreferences } from '../../preferences';
import type { DeliveryUnitAsset } from '../delivery/artifactTypes';
import type { LessonFinalSession, LessonSnapshot } from '../state/types';

export function LessonResultHeader({
  asset,
  session,
  progress,
}: {
  asset: DeliveryUnitAsset;
  session?: LessonFinalSession;
  progress: LessonSnapshot['progress'];
}) {
  const { t } = usePreferences();
  const answered = session
    ? asset.finalQuestions.filter((_, index) => session.responses[String(index)]?.selected.length > 0)
        .length
    : 0;
  const passedBefore = Boolean(progress.passedFinalSessionId && progress.passedAt);
  return (
    <header className="intro">
      <p className="eyebrow">{t('results')}</p>
      <h1>{t('fundamentalsResultsTitle', { title: asset.unit.title })}</h1>
      {session ? (
        <>
          {session.submittedAt && (
            <p className="lesson-result-session">
              {t('fundamentalsResultSubmittedAt')}:{' '}
              <time dateTime={session.submittedAt}>{session.submittedAt}</time>
            </p>
          )}
          {session.score !== null ? (
            <p className="lesson-result-score" aria-live="polite">
              {t('score', { correct: session.score, total: asset.finalQuestions.length })} ·{' '}
              {session.requiredScore} / {asset.finalQuestions.length} {t('fundamentalsResultRequired')} ·{' '}
              {Math.round(asset.finalPolicy.ratio * 100)}% {t('fundamentalsResultPassRate')}
            </p>
          ) : (
            <p role="alert">{t('fundamentalsResultNoScore')}</p>
          )}
          {session.passed === true && <p className="lesson-result-pass">{t('lessonPassed')}</p>}
          {session.passed === false && (
            <p className="lesson-result-fail">
              {t('lessonNotPassed')} · {t('fundamentalsReviewNeeded')}
            </p>
          )}
          {session.passed === false && passedBefore && <p>{t('fundamentalsResultPreviousPass')}</p>}
          <p>
            {t('answered')}: {answered} / {asset.finalQuestions.length}
          </p>
          <p>
            {t('fundamentalsResultUnansweredCount')}: {asset.finalQuestions.length - answered}
          </p>
        </>
      ) : (
        <p role="alert">{t('fundamentalsResultUnavailable')}</p>
      )}
    </header>
  );
}
