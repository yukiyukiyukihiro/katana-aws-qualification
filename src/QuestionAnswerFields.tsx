import { choiceLabel } from './choiceLabels';
import type { Attempt } from './history';
import { usePreferences } from './preferences';
import type { Question } from './questions';
import { StructuredAnswerFields, StructuredAnswerReview } from './StructuredAnswer';

type Props = {
  question: Question;
  selected: string[];
  result?: Attempt;
  busy: boolean;
  onChange: (selected: string[]) => void;
};

export function QuestionAnswerFields({ question, selected, result, busy, onChange }: Props) {
  const { t, locale } = usePreferences();
  const count = question.correct.length;
  function toggle(id: string, checked: boolean) {
    if (count === 1) onChange([id]);
    else onChange(checked ? selected.filter((item) => item !== id) : [...selected, id]);
  }
  return question.format ? (
    result ? (
      <StructuredAnswerReview question={question} selected={result.selected} />
    ) : (
      <fieldset disabled={busy}>
        <legend className="sr-only">{t('choices')}</legend>
        <StructuredAnswerFields question={question} selected={selected} onChange={onChange} />
      </fieldset>
    )
  ) : (
    <fieldset disabled={busy || !!result}>
      <legend className={result ? 'choice-legend' : 'sr-only'}>
        {result ? t('optionExplanations') : t('choices')}
      </legend>
      {question.choices.map((choice) => {
        const checked = selected.includes(choice.id);
        const correct = result?.correct.includes(choice.id);
        return (
          <div key={choice.id} className="choice-wrap">
            <label
              className={`choice ${result ? (correct ? 'right' : checked ? 'wrong' : '') : checked ? 'picked' : ''}`}
            >
              <input
                type={count === 1 ? 'radio' : 'checkbox'}
                name="answer"
                value={choice.id}
                checked={checked}
                disabled={!result && count > 1 && !checked && selected.length === count}
                onChange={() => toggle(choice.id, checked)}
              />
              <span className="letter">{choiceLabel(question.choices, choice.id)}</span>
              <span lang={question.locale ?? locale}>{choice.text}</span>
            </label>
            {result && (
              <p className="explanation">
                <strong>{correct ? t('correct') : t('incorrect')}</strong>{' '}
                <span lang={question.locale ?? locale}>{choice.explanation}</span>
              </p>
            )}
          </div>
        );
      })}
    </fieldset>
  );
}
