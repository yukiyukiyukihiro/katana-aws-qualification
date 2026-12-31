import { readFileSync } from 'node:fs';

const sqlManifest = {
  'foundation.sql': [
    '../account-merge/foundation.acl-and-functions.sql',
    '../account-merge/foundation.account-integrity.sql',
  ],
  'seed-public.sql': [
    '../account-merge/seed.catalog-and-migration.sql',
    '../account-merge/seed.owner-and-integrity.sql',
  ],
  'verify.sql': [
    'data.setup-and-events.sql',
    'data.exam-finalization.sql',
    'data.summary-and-rls.sql',
    'data.import-contract.sql',
    'data.permissions-and-reset.sql',
    'data.final-cleanup.sql',
  ],
  'verify-calendar-connections.sql': [
    'calendar.authorization-setup.sql',
    'calendar.permissions-and-sessions.sql',
    'calendar.authorization-contract.sql',
    'calendar.delivery-retry.sql',
    'calendar.delivery-contract.sql',
    'calendar.reconnect.sql',
    'calendar.cascade-cleanup.sql',
    'calendar.credential-rotation.sql',
  ],
  'verify-dashboard.sql': [
    'dashboard.seed-and-summary.sql',
    'dashboard.settings-and-isolation.sql',
    'dashboard.cleanup.sql',
  ],
  'verify-exam-history-read.sql': [
    'exam-history.permissions-and-seed.sql',
    'exam-history.chronology.sql',
    'exam-history.invalid-date-and-anon.sql',
  ],
  'verify-fundamentals-import.sql': [
    'import.profile-and-final.sql',
    'import.receipt-validation.sql',
    'import.partial-and-draft.sql',
    'import.completion-contract.sql',
  ],
  'verify-fundamentals-progress-cutover-guard.sql': [
    'cutover.setup-and-backfill.sql',
    'cutover.audit-mismatch.sql',
    'cutover.retirement-timestamps.sql',
    'cutover.lock-ordering.sql',
    'cutover.rollback-and-privileges.sql',
  ],
  'verify-fundamentals-progress-shadow-formal-concurrency.sql': [
    'shadow-concurrency.source-and-backfill.sql',
    'shadow-concurrency.candidate-final.sql',
    'shadow-concurrency.candidate-lock-order.sql',
    'shadow-concurrency.backfill-race.sql',
    'shadow-concurrency.dirty-audit.sql',
    'shadow-concurrency.reset-visibility.sql',
  ],
  'verify-fundamentals-progress-shadow-formal.sql': [
    'shadow-formal.setup-and-audit.sql',
    'shadow-formal.repair-timeout.sql',
    'shadow-formal.repair-and-locks.sql',
    'shadow-formal.reset-contract.sql',
  ],
  'verify-fundamentals-resume.sql': [
    'resume.setup-and-resolution.sql',
    'resume.draft-resolution.sql',
    'resume.owner-and-generation.sql',
    'resume.lock-race.sql',
  ],
  'verify-fundamentals-progress-retirement-all.sql': [
    'verify-fundamentals-progress-retirement-all.sql',
    'verify-fundamentals-progress-retirement-all.postflight.sql',
  ],
  'verify-fundamentals-attempt-watermarks.sql': [
    'verify-fundamentals-attempt-watermarks.sql',
    'verify-fundamentals-attempt-watermarks.stats.sql',
  ],
  'verify-fundamentals-progress-retirement.sql': [
    'verify-fundamentals-progress-retirement.sql',
    'verify-fundamentals-progress-retirement.recovery.sql',
  ],
} as const;

export function readSqlManifest(name: keyof typeof sqlManifest) {
  const parts = sqlManifest[name];
  return parts.map((part) => readFileSync(new URL(part, import.meta.url), 'utf8')).join('');
}

export const verificationSqlNames = [
  'verify.sql',
  'verify-calendar-connections.sql',
  'verify-dashboard.sql',
  'verify-exam-history-read.sql',
  'verify-fundamentals-import.sql',
  'verify-fundamentals-progress-cutover-guard.sql',
  'verify-fundamentals-progress-shadow-formal-concurrency.sql',
  'verify-fundamentals-progress-shadow-formal.sql',
  'verify-fundamentals-resume.sql',
  'verify-fundamentals-progress-retirement-all.sql',
  'verify-fundamentals-attempt-watermarks.sql',
  'verify-fundamentals-progress-retirement.sql',
] as const;
