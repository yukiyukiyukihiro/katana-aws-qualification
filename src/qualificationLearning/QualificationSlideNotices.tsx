import { PlanCompletionNotice } from '../learningPlan/PlanCompletionNotice';
import { usePreferences } from '../preferences';
import type { StudyUnit } from './types';
import type { useQualificationSlideController } from './useQualificationSlideController';

type Controller = ReturnType<typeof useQualificationSlideController>;
export function QualificationProgressNotices({ controller }: { controller: Controller }) {
  const { t } = usePreferences();
  const { saved, draftConflict, discardDraft, applyDraft, loadStored, retryCurrent } = controller;
  return (
    <>
      {' '}
      {'progress' in saved.view && saved.view.progress.unresolvedReached?.length ? (
        <p className="notice" role="status">
          {t('qualificationPositionUnresolved')}
        </p>
      ) : null}
      {draftConflict && saved.view.status === 'ready' && (
        <div className="notice layout-stack" role="alert">
          <p>{t('progressStorageConflictDescription')}</p>
          <p>{t('progressStorageConflictChoiceDescription')}</p>
          <button type="button" onClick={discardDraft}>
            {t('progressStorageConflictUseStored')}
          </button>
          <button type="button" onClick={applyDraft}>
            {t('progressStorageConflictUseCurrent')}
          </button>
        </div>
      )}
      {saved.view.status === 'save-error' && saved.view.conflict && (
        <div className="notice layout-stack">
          <p>{t('progressStorageConflictDescription')}</p>
          <p>{t('qualificationUseSavedWarning')}</p>
          {saved.view.resolveError && <p role="alert">{t('progressStorageConflictFailed')}</p>}
          <button type="button" onClick={() => void loadStored()}>
            {t('progressStorageConflictUseStored')}
          </button>
          <button type="button" onClick={() => void retryCurrent()}>
            {t('progressStorageConflictUseCurrent')}
          </button>
        </div>
      )}
    </>
  );
}

export function QualificationCompletionNotice({
  controller,
  unit,
}: {
  controller: Controller;
  unit: StudyUnit;
}) {
  const { saved, completion, retryAccess, href } = controller;
  const retryLoad =
    saved.view.status === 'load-error' || completion.retryLoad
      ? () => {
          if (saved.view.status === 'load-error') saved.reload();
          if (completion.retryLoad) completion.retryLoad();
          else retryAccess?.();
        }
      : undefined;

  return (
    <PlanCompletionNotice
      retry={completion.retry}
      retryLoad={retryLoad}
      scopeUnavailable={completion.scopeUnavailable}
      restartHref={unit.checkpoints[0] && href(`check/${unit.checkpoints[0].id}`)}
    />
  );
}
