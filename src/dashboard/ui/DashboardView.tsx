import { useRef, useState } from 'react';
import { Announcements } from '../../announcements/Announcements';
import { savedPlanAlignment } from '../../learningPlan/savedPlanAlignment';
import { MilestonesPanel } from '../../milestones/MilestonesPanel';
import { useMilestones } from '../../milestones/useMilestones';
import { PageIntro } from '../../PageIntro';
import { usePreferences } from '../../preferences';
import type { DashboardViewProps } from '../viewTypes';
import { DashboardDensityContext } from '../visual/DashboardDensity';
import { DashboardControls } from './DashboardControls';
import { DashboardOverview } from './DashboardOverview';
import { DashboardRecommendation } from './DashboardRecommendation';
import { DashboardSections } from './DashboardSections';
import { DashboardWeek } from './DashboardWeek';
import { dashboardDisplayFacets } from './dashboardDisplayFacets';
import {
  type DashboardDensity,
  readDashboardDensity,
  saveDashboardDensity,
} from './dashboardPresentation';
import './dashboard.css';
import './dashboard-recommendation.css';
import {
  DashboardAccountPitch,
  DashboardConsentNotice,
  DashboardHeading,
} from './DashboardGuestNotices';
import { DashboardPendingNotices } from './DashboardPendingNotices';

export function DashboardView(props: DashboardViewProps) {
  const { locale, t } = usePreferences();
  const [density, setDensity] = useState(readDashboardDensity);
  const [section, setSection] = useState('activity');
  const [showUnconfiguredPlans, setShowUnconfiguredPlans] = useState(false);
  const details = useRef<HTMLHeadingElement>(null);
  const allowed = props.owner === 'member' || props.consented;
  const milestones = useMilestones(allowed ? (props.milestoneApi ?? null) : null);
  const timezone = props.preferences.filters.timezone;
  const planProgress = milestones?.tracking
    ? savedPlanAlignment(milestones.tracking, locale, new Date().toISOString(), timezone)
    : undefined;
  const completedPlanRows = new Set(
    planProgress?.activities
      .filter(({ status }) => status === 'completed')
      .map(({ certificationId, id }) => `plan:${certificationId}:${id}`),
  );
  const planning =
    milestones && completedPlanRows.size > 0
      ? {
          ...milestones,
          items: milestones.items.map((row) =>
            completedPlanRows.has(row.id) ? { ...row, completed: true } : row,
          ),
        }
      : milestones;
  const hasPlanningWidget = props.preferences.widgets.some(
    ({ kind, visible }) => kind === 'milestones' && visible,
  );
  const showPlanning = () => {
    if (hasPlanningWidget) setSection('planning');
    else setShowUnconfiguredPlans(true);
    requestAnimationFrame(() => {
      details.current?.focus();
      details.current?.scrollIntoView({ block: 'start' });
    });
  };
  const changeDensity = (next: DashboardDensity) => {
    setDensity(next);
    saveDashboardDensity(next);
  };
  const ready = [...props.data.values()].find((state) => state.status === 'ready');
  const facets = dashboardDisplayFacets(
    ready?.status === 'ready' ? ready.summary.facets : undefined,
    props.lessons.items,
  );
  return (
    <main id="main" className="shell dashboard-page">
      <PageIntro>
        <DashboardHeading locale={locale} owner={props.owner} consented={props.consented} />
      </PageIntro>
      {!props.consented && props.owner === 'guest' && (
        <DashboardConsentNotice
          locale={locale}
          storageControl={props.storageControl}
          onConsent={props.onConsent}
        />
      )}
      {allowed && (
        <div className="dashboard-recommendations">
          <DashboardRecommendation {...props} planProgress={planProgress} />
          <DashboardOverview recommendation={props.recommendation} lessons={props.lessons} />
          <DashboardWeek
            milestones={milestones}
            timezone={timezone}
            aligned={planProgress}
            onPlanning={showPlanning}
          />
        </div>
      )}
      <div className="dashboard-toolbar">
        {props.storageControl}
        {allowed && (
          <DashboardControls {...props} facets={facets} density={density} onDensity={changeDensity} />
        )}
      </div>
      {allowed && (
        <DashboardPendingNotices
          locale={locale}
          pending={props.pendingLearning}
          unreadable={props.syncUnreadable}
          dirty={props.dirty}
        />
      )}
      {allowed && (
        <section className="dashboard-detail-section" aria-labelledby="dashboard-details-title">
          <h2 id="dashboard-details-title" ref={details} tabIndex={-1}>
            {t('dashboardRecommendationDetails')}
          </h2>
          {showUnconfiguredPlans && !hasPlanningWidget && (
            <MilestonesPanel
              model={planning}
              timezone={props.preferences.filters.timezone}
              certificationIds={null}
              chart="table"
              id="dashboard-plan-management"
            />
          )}
          <DashboardDensityContext.Provider value={density}>
            <DashboardSections
              {...props}
              density={density}
              milestones={planning}
              requestedSection={section}
              onSection={setSection}
            />
          </DashboardDensityContext.Provider>
        </section>
      )}
      <Announcements />
      {props.owner === 'guest' && props.consented && <DashboardAccountPitch locale={locale} />}
    </main>
  );
}
