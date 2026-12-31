import { clearPracticeDraftsForOwner } from '../practiceSessionDraft';
import { clearQualificationDraftsForOwner } from '../qualificationLearning/qualificationDraftPersistence';
import type { BrowserStorage } from './guest';
import type { ProgressOwner } from './types';

export async function resetProgressWithDrafts(
  reset: () => Promise<void>,
  owner: ProgressOwner,
  storage: BrowserStorage,
) {
  await reset();
  clearQualificationDraftsForOwner(owner);
  if (owner.kind === 'member') clearPracticeDraftsForOwner(owner, storage);
}
