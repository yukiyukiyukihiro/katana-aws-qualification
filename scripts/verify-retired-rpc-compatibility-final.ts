import { requestAsRole } from '../test/data/rest-client';
import { readLessonSnapshot } from '../src/fundamentals/state/snapshotCodec';
import type { LessonRecordAsset } from '../src/fundamentals/delivery/recordAsset';

export async function verifyRetiredFinal(
  userId: string,
  asset: LessonRecordAsset,
  sessionId: string,
  initialRevision: number,
) {
  let revision = initialRevision;
  for (let position = 0; position < asset.finalQuestions.length; position += 1) {
    const question = asset.finalQuestions[position];
    const response = await requestAsRole(
      '/rpc/save_fundamentals_final_response',
      'authenticated',
      userId,
      {
        method: 'POST',
        body: {
          p_session_id: sessionId,
          p_expected_revision: revision,
          p_position: position,
          p_question_ref: {
            questionId: question.id,
            revision: question.revision,
            sourceVersion: question.version,
          },
          p_selected: ['b'],
          p_expected_generation: 0,
          p_receipt_id: `e1e1e1e1-e1e1-41e1-81e1-e1e1e1e1e1${String(position).padStart(2, '0')}`,
          p_duration_ms: 10,
          p_cursor_position: position,
        },
      },
    );
    if (!response.ok)
      throw new Error(`legacy final response failed: ${response.status} ${await response.text()}`);
    const snapshot = await response.json();
    readLessonSnapshot(snapshot, asset);
    revision = snapshot.sessions.find(
      (session: { sessionId: string }) => session.sessionId === sessionId,
    )?.revision;
    if (typeof revision !== 'number') throw new Error('legacy final response omitted session revision');
  }
  const finalized = await requestAsRole('/rpc/finalize_fundamentals_final', 'authenticated', userId, {
    method: 'POST',
    body: { p_session_id: sessionId, p_expected_revision: revision, p_expected_generation: 0 },
  });
  if (!finalized.ok)
    throw new Error(`legacy finalize failed: ${finalized.status} ${await finalized.text()}`);
  readLessonSnapshot(await finalized.json(), asset);
}
