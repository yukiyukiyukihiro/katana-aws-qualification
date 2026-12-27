import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { parseDeliveryIndex } from '../../src/fundamentals/delivery/loadIndex';
import { parseDeliveryUnit } from '../../src/fundamentals/delivery/loadUnit';

const deliveryRoot = resolve(import.meta.dir, '../../public/fundamentals/delivery');
const deliveryIndex = parseDeliveryIndex(
  JSON.parse(readFileSync(resolve(deliveryRoot, 'index.json'), 'utf8')),
);
const cloudConceptsEntry = deliveryIndex.units.find(
  (entry) => entry.unitId === 'fundamentals.cloud-concepts',
);
if (!cloudConceptsEntry) throw new Error('Missing cloud-concepts delivery fixture.');
const cloudConceptsAsset = parseDeliveryUnit(
  JSON.parse(readFileSync(resolve(deliveryRoot, `${cloudConceptsEntry.slug}.json`), 'utf8')),
  cloudConceptsEntry,
);
// 互換性を検証するため、現行と同じ採点規則を持つ検証専用の旧版を用いる。
const historicalVersion = createHash('sha256')
  .update(`pr254-browser-compatible:${cloudConceptsAsset.contentVersion}`)
  .digest('hex');

function sql(value: unknown) {
  return `'${String(value).replaceAll("'", "''")}'`;
}

function catalogPlan() {
  return cloudConceptsAsset.steps
    .filter((step) => step.kind !== 'final')
    .map((step, position) => {
      if (step.kind !== 'checkpoint') return { position, kind: 'slide', id: step.id, required: true };
      const question = cloudConceptsAsset.checkpoints.find((item) => item.id === step.assessmentId);
      if (!question) throw new Error(`Missing checkpoint fixture: ${step.id}`);
      return {
        position,
        kind: 'checkpoint',
        id: step.id,
        required: true,
        question: {
          questionId: question.id,
          revision: question.revision,
          sourceVersion: question.version,
          category: question.category,
          selectionPolarity: question.selectionPolarity,
          requiredChoices: question.requiredChoices,
          explanationRef: `checkpoint:${question.id}`,
          choiceIds: question.choices.map((choice) => choice.id),
          correctChoiceIds: question.correct,
        },
      };
    });
}

function catalogQuestions() {
  return cloudConceptsAsset.finalQuestions.map((question, position) => ({
    position,
    questionId: question.id,
    revision: question.revision,
    sourceVersion: question.version,
    category: question.category,
    selectionPolarity: question.selectionPolarity,
    requiredChoices: question.requiredChoices,
    choiceIds: question.choices.map((choice) => choice.id),
    correctChoiceIds: question.correct,
  }));
}

export { catalogPlan, catalogQuestions, cloudConceptsAsset, historicalVersion, sql };
