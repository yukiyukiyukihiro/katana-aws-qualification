import { requestAsRole } from '../test/data/rest-client.ts';

export const userId = '51515151-5151-4515-8515-515151515151';
export const generation = 0;
export const auditUnit = 'fundamentals.pr225-audit-candidate-only';
export const requiredUnit = 'fundamentals.pr225-required-final-start';
export const replayUnit = 'fundamentals.pr225-final-replay';
export const version = 'review-v1';
export const requiredSessionId = '52525252-5252-4525-8525-525252525252';
export const replaySessionId = '53535353-5353-4535-8535-535353535353';
export const sqlLiteral = (value: unknown) => `'${String(value).replaceAll("'", "''")}'`;
export function finalQuestions(prefix: string) {
  return Array.from({ length: 12 }, (_, index) => ({
    position: index,
    questionId: `${prefix}-final-${index + 1}`,
    revision: 1,
    sourceVersion: version,
    category: 'review',
    selectionPolarity: 'correct',
    requiredChoices: 1,
    choiceIds: ['a', 'b'],
    correctChoiceIds: ['a'],
  }));
}
export function catalogSql(unitId: string, plan: unknown[], questions: unknown[]) {
  return `insert into public.published_fundamentals_catalogs(unit_id, content_version, content_hash, plan, final_questions)
    values (${sqlLiteral(unitId)}, ${sqlLiteral(version)}, extensions.digest(${sqlLiteral(unitId)}, 'sha256'),
      ${sqlLiteral(JSON.stringify(plan))}::jsonb, ${sqlLiteral(JSON.stringify(questions))}::jsonb);`;
}
export async function rpc<T>(name: string, body: Record<string, unknown>) {
  const response = await requestAsRole(`/rpc/${name}`, 'authenticated', userId, {
    method: 'POST',
    body,
  });
  const text = await response.text();
  if (!response.ok) throw new Error(`${name} failed: ${response.status} ${text}`);
  return JSON.parse(text) as T;
}
export const requiredPlan = [
  { position: 1, kind: 'slide', id: 'required-slide', required: true },
  {
    position: 2,
    kind: 'checkpoint',
    id: 'required-checkpoint-step',
    required: true,
    question: {
      questionId: 'required-checkpoint-question',
      revision: 1,
      sourceVersion: version,
      category: 'review',
      selectionPolarity: 'correct',
      requiredChoices: 1,
      explanationRef: 'checkpoint:required-checkpoint-question',
      choiceIds: ['a', 'b'],
      correctChoiceIds: ['a'],
    },
  },
];
export const replayPlan = [{ position: 1, kind: 'slide', id: 'replay-slide', required: true }];
