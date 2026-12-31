import { remainingLabel } from './exam';
import { usePreferences } from './preferences';

export function ExamProgress({
  position,
  total,
  unanswered,
  deadline,
  now,
}: {
  position: number;
  total: number;
  unanswered: number;
  deadline: number;
  now: number;
}) {
  const { t } = usePreferences();
  return (
    <div className={`exam-bar ${deadline - now <= 300_000 ? 'ending' : ''}`}>
      <div>
        <strong>{t('position', { current: position + 1, total })}</strong>
        <br />
        <span>
          {t('answered')} {total - unanswered} · {t('unanswered')} {unanswered}
        </span>
      </div>
      <div className="exam-clock" role="timer" aria-label={t('remaining')}>
        {remainingLabel(deadline, now)}
      </div>
    </div>
  );
}
