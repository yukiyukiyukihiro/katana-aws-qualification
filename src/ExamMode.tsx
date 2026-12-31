import { useEffect, useRef, useState } from 'react';
import type { ExamBlueprint } from './certifications';
import { ExamNavigation, type Filter } from './ExamNavigation';
import { ExamProgress } from './ExamProgress';
import { ExamQuestion } from './ExamQuestion';
import { ExamResults } from './ExamResults';
import { ExamResultsButton } from './ExamResultsButton';
import { ExamSaveError } from './ExamSaveError';
import { ExamSetup } from './ExamSetup';
import { getResponse } from './exam';
import type { Attempt } from './history';
import { usePreferences } from './preferences';
import type { Question } from './questions';
import { SiteAd } from './SiteAd';
import { useExamSession } from './useExamSession';

export function ExamMode({
  bank,
  archivedBank,
  history,
  onSaved,
  blueprint,
  examKey,
  practiceQuestions,
  certificationId,
}: {
  certificationId: string;
  bank: Question[];
  practiceQuestions: Question[];
  archivedBank: Question[];
  blueprint: ExamBlueprint;
  examKey: string;
  history: Attempt[];
  onSaved: (history: Attempt[], indexFailed: boolean) => void;
}) {
  const { t } = usePreferences();
  const [filter, setFilter] = useState<Filter>('all');
  const [showAll, setShowAll] = useState(false);
  const questionHeading = useRef<HTMLHeadingElement>(null);
  const session = useExamSession({
    bank,
    archivedBank,
    history,
    onSaved,
    blueprint,
    examKey,
    practiceQuestions,
    onStart: () => {
      setFilter('all');
      setShowAll(false);
    },
    certificationId,
  });
  const { draft, error, correctRevision, question, key, expired } = session;
  const busy = session.submitting || session.saving || session.reloading;
  useEffect(() => {
    if (draft?.position !== undefined) questionHeading.current?.focus();
  }, [draft?.position]);

  if (session.completed)
    return (
      <ExamResults
        attempts={session.attempts}
        byKey={session.byKey}
        choiceOrders={draft?.choiceOrders}
        blueprint={blueprint}
        available={session.available}
        saving={busy}
        error={error}
        showAll={showAll}
        onShowAll={setShowAll}
        onStart={session.start}
        t={t}
      />
    );
  if (!draft)
    return (
      <>
        <ExamSetup
          blueprint={blueprint}
          available={session.available}
          saving={busy}
          onStart={session.start}
          error={error}
          t={t}
        />
        <SiteAd placement="inline" />
        {history.some((attempt) => attempt.mode === 'exam' && attempt.examId) ? (
          <ExamResultsButton disabled={busy} onClick={() => void session.loadSubmittedExam()} t={t} />
        ) : null}
      </>
    );
  if (!correctRevision || !question) return <p role="alert">{t('cannotResume')}</p>;
  const response = getResponse(draft, key);
  return (
    <>
      <ExamProgress
        position={draft.position}
        total={session.questions.length}
        unanswered={session.unanswered}
        deadline={draft.deadline}
        now={session.now}
      />
      {expired && <p className="notice">{t('expired')}</p>}
      <ExamSaveError busy={busy} error={error} onReload={session.reload} t={t} />
      <SiteAd placement="inline" />
      <ExamQuestion
        draft={draft}
        question={question}
        choiceOrder={session.choiceOrder}
        response={response}
        expired={expired}
        submitting={busy}
        t={t}
        heading={questionHeading}
        onUpdate={session.update}
      />
      <ExamNavigation
        draft={draft}
        questions={session.questions}
        filter={filter}
        expired={expired}
        submitting={busy}
        unanswered={session.unanswered}
        dialog={session.dialog}
        t={t}
        onFilter={setFilter}
        onUpdate={session.update}
        onSubmit={() => void session.submit()}
      />
    </>
  );
}
