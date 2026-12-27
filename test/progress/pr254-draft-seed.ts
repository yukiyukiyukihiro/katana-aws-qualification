import { spawnSync } from 'node:child_process';
import {
  catalogPlan,
  catalogQuestions,
  cloudConceptsAsset,
  historicalVersion,
} from './pr254-draft-seed-catalog';
import { draftSetup } from './pr254-draft-seed-setup';

export function seedPr254Draft(userId: string) {
  if (!/^[0-9a-f-]{36}$/i.test(userId)) throw new Error('Invalid user id.');
  const sessionId = crypto.randomUUID();
  const plan = catalogPlan();
  const questions = catalogQuestions();
  const setup = draftSetup(userId, sessionId, plan, questions);
  const result = spawnSync(
    'docker',
    [
      'compose',
      '-f',
      'test/data/compose.yml',
      'exec',
      '-T',
      'database',
      'psql',
      '-v',
      'ON_ERROR_STOP=1',
      '-U',
      'supabase_auth_admin',
      '-d',
      'kaq_data',
      '-f',
      '-',
    ],
    { input: setup, encoding: 'utf8', env: process.env },
  );
  if (result.status !== 0) {
    throw new Error(result.stderr || 'P1 browser fixture setup failed');
  }
  return { sessionId, contentVersion: historicalVersion };
}

export { cloudConceptsAsset, historicalVersion };
