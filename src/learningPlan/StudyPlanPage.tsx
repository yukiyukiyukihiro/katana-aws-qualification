import { localePath } from '../locales';
import { usePreferences } from '../preferences';
import { CalendarAuthorizationNotice } from './CalendarAuthorizationNotice';
import { connectedCalendarsEnabled } from './CalendarProviderConnections';
import { PlanSaveActions } from './PlanSaveActions';
import { SavedPlansPanel } from './SavedPlansPanel';
import { StudyPlanForm } from './StudyPlanForm';
import { StudyPlanResult } from './StudyPlanResult';
import { draftFromPlan } from './savedPlanDraft';
import { useStudyPlanWorkspace } from './useStudyPlanWorkspace';
import { useSavedLearningPlans } from './useSavedLearningPlans';
import './study-plan.css';
import './study-plan-evidence.css';
import './saved-plan.css';

function StudyPlanWorkspace({ model }: { model: ReturnType<typeof useSavedLearningPlans> }) {
  const { locale, t } = usePreferences();
  const { draft, view, busy, loading, prepare, calendarPlanChanged, persist, changeDraft, reload } =
    useStudyPlanWorkspace(model);
  return (
    <main id="main" className="shell learning-plan">
      <header className="learning-plan-heading">
        <h1>{t('learningPlanTitle')}</h1>
        <p>{t('learningPlanIntro')}</p>
        <a href={localePath(locale, 'dashboard')}>{t('accountDashboard')}</a>
      </header>
      {connectedCalendarsEnabled && <CalendarAuthorizationNotice />}
      {calendarPlanChanged && <p role="alert">{t('learningPlanCalendarPlanChanged')}</p>}
      <SavedPlansPanel
        model={model}
        disabled={busy}
        onOpen={(plan) => void prepare(draftFromPlan(plan), plan)}
        onReload={reload}
      />
      <StudyPlanForm
        draft={draft}
        disabled={busy}
        onChange={changeDraft}
        onSubmit={() => void prepare(draft)}
      />
      {loading && <p role="status">{t('accountLoading')}</p>}
      {view.status === 'failed' && <p role="alert">{t('learningPlanLoadError')}</p>}
      {view.status === 'ready' && (
        <StudyPlanResult
          name={view.name}
          content={view.content}
          schedule={view.schedule}
          actions={
            view.schedule.status === 'scheduled' && (
              <PlanSaveActions
                draft={draft}
                schedule={view.schedule}
                saved={view.saved}
                model={model}
                onSave={(plan) => void persist(plan)}
              />
            )
          }
        />
      )}
    </main>
  );
}

export default function StudyPlanPage() {
  const model = useSavedLearningPlans();
  const { t } = usePreferences();
  if (model.authLoading) {
    return (
      <main id="main" className="shell learning-plan">
        <h1>{t('learningPlanTitle')}</h1>
        <p role="status">{t('accountLoading')}</p>
      </main>
    );
  }
  return <StudyPlanWorkspace key={model.memberId ?? 'guest'} model={model} />;
}
