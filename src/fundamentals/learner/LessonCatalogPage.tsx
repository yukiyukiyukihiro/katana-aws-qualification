import { usePreferences } from '../../preferences';
import { ProgressGate } from '../../progress/ProgressGate';
import { navigateLesson } from '../delivery/useLessonLocation';
import type { LessonMigrationAccess } from '../state/importTypes';
import type { LessonServices } from '../state/services';
import { LessonArchivedRecords } from './LessonArchivedRecords';
import { LessonCatalog } from './LessonCatalog';
import { useLessonCatalog } from './useLessonCatalog';
import { LessonMigrationList } from './LessonMigrationList';

type LessonCatalogPageProps = {
  services: LessonServices;
  migrationAccess?: () => LessonMigrationAccess | null;
};

export function LessonCatalogPage({ services, migrationAccess }: LessonCatalogPageProps) {
  const { locale, t } = usePreferences();
  const { index, summaries, loading, failed, summaryFailed, currentHistory, refresh } = useLessonCatalog(
    services,
    locale,
  );
  return (
    <ProgressGate>
      {migrationAccess && (
        <LessonMigrationList services={services} access={migrationAccess} onImported={refresh} />
      )}
      {failed || !index ? (
        <main id="main" className="shell fundamentals-page">
          {loading ? (
            <p role="status">{t('fundamentalsLoading')}</p>
          ) : (
            <>
              <p role="alert">{t('fundamentalsLoadError')}</p>
              <button type="button" onClick={refresh}>
                {t('fundamentalsReload')}
              </button>
            </>
          )}
        </main>
      ) : (
        <LessonCatalog
          index={index}
          summaries={summaries}
          loading={loading}
          pastPassUnitIds={
            currentHistory?.records
              ?.filter(({ summary }) => summary.passedAt)
              .map(({ unit }) => unit.unitId) ?? []
          }
          historyLoading={!currentHistory}
          historyUnavailable={Boolean(currentHistory && !currentHistory.records)}
          error={summaryFailed ? t('fundamentalsHistoryUnavailable') : undefined}
          summaryUnavailable={summaryFailed}
          pendingUnitIds={index.units
            .filter((unit) => services.outbox?.hasPending(unit))
            .map((unit) => unit.unitId)}
          onRetry={refresh}
          onNavigate={navigateLesson}
        />
      )}
      {index && currentHistory && (
        <LessonArchivedRecords
          services={services}
          index={index}
          records={currentHistory.records}
          onRefresh={refresh}
        />
      )}
    </ProgressGate>
  );
}
