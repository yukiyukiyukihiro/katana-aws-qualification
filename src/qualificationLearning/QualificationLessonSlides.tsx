import { LessonSlideShell } from '../fundamentals/learner/LessonSlideShell';
import { GlossaryLinks } from '../GlossaryLinks';
import { imageSlot } from '../images/catalog';
import { ImageSlot } from '../images/ImageSlot';
import {
  QualificationProgressNotices,
  QualificationCompletionNotice,
} from './QualificationSlideNotices';
import type { Locale } from '../locales';
import { usePreferences } from '../preferences';
import studyCopy from './copy.json' with { type: 'json' };
import type { LearningRoute } from './LearningViews';
import { qualificationPrerequisitePath } from './routes';
import { StudyCheckpointForm } from './StudyCheckpoint';
import { StudySectionMaterial } from './StudySectionMaterial';
import type { StudyUnit } from './types';
import { useQualificationSlideController } from './useQualificationSlideController';

export function QualificationLessonSlides({
  route,
  unit,
  canonical,
  locale,
  requestedStep,
}: {
  route: LearningRoute;
  unit: StudyUnit;
  canonical: StudyUnit;
  locale: Locale;
  requestedStep?: string;
}) {
  const { t } = usePreferences();
  const copy = studyCopy[locale];
  const controller = useQualificationSlideController(route, unit, canonical, locale, requestedStep);
  const {
    steps,
    choices,
    completion,
    saved,
    position,
    step,
    previous,
    next,
    nextUnitId,
    catalogHref,
    articleHref,
    href,
    response,
    draftConflict,
    moveTo,
    advance,
    updateResponse,
    retrySave,
    leave,
  } = controller;

  const retryRefresh = saved.view.status === 'ready' ? saved.view.retryRefresh : undefined;
  return (
    <LessonSlideShell
      step={{
        id: step.id,
        kind: step.kind,
        label: step.kind === 'reading' ? step.section.title : copy.checkpoints,
        position: position + 1,
        totalSteps: steps.length,
        remainingSteps: steps.length - position - 1,
      }}
      unitTitle={unit.title}
      catalogHref={catalogHref}
      catalogLabel={copy.back}
      onCatalog={leave}
      saving={completion.saving || saved.view.status === 'saving'}
      error={
        saved.view.status === 'save-error'
          ? t(saved.view.conflict ? 'progressStorageConflictTitle' : 'studySaveFailed')
          : retryRefresh && t('progressCloudLoadFailed')
      }
      onRetry={saved.view.status === 'save-error' && !saved.view.conflict ? retrySave : retryRefresh}
      previousHref={previous ? href(previous.id) : undefined}
      onPrevious={previous ? () => moveTo(previous.id) : undefined}
      onNext={
        completion.saving ||
        saved.view.status !== 'ready' ||
        draftConflict ||
        (step.kind === 'checkpoint' && !response?.submitted)
          ? undefined
          : advance
      }
      nextLabel={next ? undefined : nextUnitId ? copy.nextUnit : t('exam')}
    >
      <div className="qualification-lesson qualification-slide">
        <QualificationProgressNotices controller={controller} />
        {position === 0 && (
          <>
            <p className="qualification-objective">{unit.objective}</p>
            <nav className="qualification-related" aria-label={unit.title}>
              <a href={articleHref}>{copy.article}</a>
              {unit.prerequisites.map((prerequisite) => {
                const path = qualificationPrerequisitePath(locale, prerequisite);
                return (
                  <a key={path} href={path}>
                    {prerequisite.title}
                  </a>
                );
              })}
            </nav>
          </>
        )}
        {step.kind === 'reading' ? (
          <StudySectionMaterial
            locale={locale}
            courseId={route.courseId}
            unitId={unit.id}
            section={step.section}
            paragraphs={step.paragraphs}
          />
        ) : (
          <>
            <StudyCheckpointForm
              key={step.question.id}
              question={{ ...step.question, choices: choices[step.question.id] }}
              response={response}
              waiting={completion.waiting || saved.view.status !== 'ready' || draftConflict}
              lockSelection={
                saved.view.status === 'loading' ||
                saved.view.status === 'saving' ||
                saved.view.status === 'save-error' ||
                draftConflict
              }
              onChange={(updated) => void updateResponse(step.question.id, updated)}
            />
            {response?.submitted && (
              <ImageSlot
                id={imageSlot('qualification-checkpoint', route.courseId, unit.id, step.question.id)}
                locale={locale}
                expandLabel={copy.openDiagram}
              />
            )}
          </>
        )}
        {position === 0 && <GlossaryLinks locale={locale} terms={unit.glossaryTerms} />}
        <QualificationCompletionNotice controller={controller} unit={unit} />
      </div>
    </LessonSlideShell>
  );
}
