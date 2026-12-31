import { expect, test } from 'bun:test';
import { aggregateDashboard } from '../src/dashboard/aggregate';
import { dashboardDefaults } from '../src/dashboard/preferences';
import { formatDashboardValue } from '../src/dashboard/visual/format';
import type { DashboardWidget } from '../src/dashboard/preferenceTypes';
import type { DashboardSummary } from '../src/dashboard/summaryTypes';
import { messages } from '../src/messages';
import { base, query, records } from './dashboard-fixture';

test('compact exam results keep legacy records accessible alongside the timeline', () => {
  const legacy = records.exams[0];
  const current = {
    ...legacy,
    examId: 'exam-current',
    submittedAt: '2026-11-19T15:02:00Z',
    questionCount: 1,
  };
  const summary = aggregateDashboard(
    {
      ...records,
      exams: [...records.exams, current],
      events: [
        ...records.events,
        {
          ...base,
          eventId: 'current-answer',
          examId: current.examId,
          certificationId: current.certificationId,
          mode: 'exam',
          context: 'exam',
        },
      ],
    },
    query,
  );
  const widget = dashboardDefaults('Asia/Tokyo').widgets.find(({ kind }) => kind === 'exams');
  if (!widget) throw new Error('Exam widget is missing.');
  const render = (includeLegacy: boolean) =>
    renderPanel(
      { ...widget, metric: 'accuracy' },
      includeLegacy
        ? summary
        : { ...summary, exams: summary.exams.filter((exam) => exam.submittedAt !== null) },
    );

  const mixed = render(true);
  expect(mixed).toContain('dashboard-viz-svg');
  expect(mixed).toContain('<details class="dashboard-viz-details">');
  expect(mixed).toContain(messages.en.dashboardUnknownSubmitted);
  expect(mixed).toContain(formatDashboardValue(90_000, 'durationMs', 'en', ''));
  expect(render(false)).not.toContain('<table');
});

function renderPanel(widget: DashboardWidget, summary: DashboardSummary) {
  const child = Bun.spawnSync([process.execPath, 'scripts/dashboard-session-render-fixture.ts'], {
    stdin: new TextEncoder().encode(JSON.stringify({ widget, summary })),
  });
  expect(child.exitCode, child.stderr.toString()).toBe(0);
  return child.stdout.toString();
}

test('compact review charts keep the detail table collapsed unless selected as a table', () => {
  const widget = dashboardDefaults('Asia/Tokyo').widgets.find(({ kind }) => kind === 'reviews');
  if (!widget) throw new Error('Review widget is missing.');
  const summary = aggregateDashboard(records, query);
  expect(summary.review.length).toBeGreaterThan(0);
  const chart = renderPanel({ ...widget, chart: 'bar' }, summary);
  expect(chart).toContain('<details class="dashboard-viz-details">');
  const table = renderPanel({ ...widget, chart: 'table' }, summary);
  expect(table).toContain('<table');
  expect(table).not.toContain('<details class="dashboard-viz-details">');
});
