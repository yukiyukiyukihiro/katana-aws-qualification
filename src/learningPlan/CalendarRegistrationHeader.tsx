import { usePreferences } from '../preferences';

export function CalendarRegistrationHeader({
  destination,
  timedZone,
  timeZone,
  invalid,
  onChange,
}: {
  destination: string;
  timedZone?: string;
  timeZone: string;
  invalid: boolean;
  onChange(value: string): void;
}) {
  const { t } = usePreferences();
  return (
    <>
      <p>
        <strong>{t('learningPlanCalendarReviewDestination', { destination })}</strong>
      </p>
      {timedZone !== undefined && <p>{timedZone}</p>}
      {invalid && (
        <label>
          {t('learningPlanCalendarTimeZone')}
          <input
            type="text"
            value={timeZone}
            onChange={(event) => onChange(event.target.value)}
            aria-invalid={invalid}
            autoComplete="off"
            spellCheck={false}
          />
        </label>
      )}
    </>
  );
}
