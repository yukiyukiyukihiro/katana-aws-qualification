import { useRef, useState } from 'react';
import type { Message } from '../messages';
import { usePreferences } from '../preferences';
import { calendarDeliveryProblem, calendarPreviewError } from './calendarConnectionOutcome';
import type { previewPlanCalendar } from './calendarPreview';
import { type CalendarRegistrationProps, registrationSchedule } from './calendarRegistrationHelpers';
import type { CalendarDeliveryOutcome } from './connectedCalendarClient';
import { browserIanaTimeZone, validIanaTimeZone } from './connectedCalendarResponse';
import { CalendarRegistrationItems } from './CalendarRegistrationItems';
import { CalendarRegistrationHeader } from './CalendarRegistrationHeader';

export function CalendarRegistration({
  client,
  destination,
  request,
  input,
  disabled,
  onBusy,
  onRegistered,
  onConnectionChanged,
}: CalendarRegistrationProps) {
  const { locale, t } = usePreferences();
  const [review, setReview] = useState<ReturnType<typeof previewPlanCalendar>>();
  const [results, setResults] = useState<CalendarDeliveryOutcome[]>();
  const [busy, setBusy] = useState(false);
  const inFlight = useRef(false);
  const [problem, setProblem] = useState<Message>();
  const [destinationTimeZone, setDestinationTimeZone] = useState(browserIanaTimeZone);
  const outlookAllDay = request.provider === 'outlook' && request.mode.kind === 'all-day';
  const unavailable = disabled || busy || problem === 'learningPlanCalendarConnectionChanged';
  const invalidTimeZone = outlookAllDay && !validIanaTimeZone(destinationTimeZone);
  async function confirm() {
    if (inFlight.current || unavailable || invalidTimeZone || !input.selected.size) return;
    inFlight.current = true;
    const selected = new Set(input.selected);
    const mode = { ...input.mode };
    const snapshot = { ...input, selected, mode };
    const delivery = { ...request, mode };
    onBusy(true);
    setBusy(true);
    setProblem(undefined);
    try {
      let items: ReturnType<typeof previewPlanCalendar>;
      try {
        const module = await import('./calendarPreview');
        items = module.previewPlanCalendar(snapshot);
      } catch (error) {
        setProblem(calendarPreviewError(error));
        return;
      }
      if (items.some(({ item }) => !item.href)) {
        setProblem('learningPlanCalendarPlanChanged');
        return;
      }
      setReview(items);
      const result = await client.deliver({
        ...delivery,
        mode: outlookAllDay ? { kind: 'all-day', timeZone: destinationTimeZone } : delivery.mode,
        locale,
        activityIds: items.map(({ item }) => item.id),
      });
      if (Array.isArray(result)) {
        setResults(result);
        if (result.some((entry) => entry.status === 'created' || entry.status === 'existing'))
          onRegistered?.();
      } else {
        setProblem(calendarDeliveryProblem(result));
        if (result.status === 'stale-connection') onConnectionChanged?.(request.calendarId);
      }
    } catch {
      setProblem('learningPlanCalendarConnectionError');
    } finally {
      inFlight.current = false;
      onBusy(false);
      setBusy(false);
    }
  }
  const schedule = registrationSchedule(locale, review, request.mode);
  const canRetry = results?.some(
    ({ status }) => status === 'retryable' || (status === 'unknown' && request.provider === 'google'),
  );
  return (
    <section className="layout-stack" aria-busy={busy}>
      {problem && <p role="alert">{t(problem)}</p>}
      {busy && <p role="status">{t('learningPlanCalendarRegistering')}</p>}
      <CalendarRegistrationHeader
        destination={destination}
        timedZone={
          review && schedule && request.mode.kind === 'timed' ? request.mode.timeZone : undefined
        }
        timeZone={destinationTimeZone}
        invalid={invalidTimeZone}
        onChange={setDestinationTimeZone}
      />
      {!review || !schedule ? (
        <button
          type="button"
          className="primary"
          disabled={unavailable || invalidTimeZone || !input.selected.size}
          onClick={() => void confirm()}
        >
          {t('learningPlanCalendarActions')}
        </button>
      ) : (
        <>
          <CalendarRegistrationItems review={review} results={results} schedule={schedule} />
          <div className="plan-calendar-selection">
            {(!results || canRetry) && (
              <button
                type="button"
                className="primary"
                disabled={unavailable || invalidTimeZone}
                onClick={() => void confirm()}
              >
                {t(results ? 'learningPlanCalendarDeliveryRetry' : 'learningPlanCalendarConfirm')}
              </button>
            )}
            <button
              type="button"
              disabled={busy}
              onClick={() => {
                setReview(undefined);
                setResults(undefined);
                if (problem !== 'learningPlanCalendarConnectionChanged') setProblem(undefined);
              }}
            >
              {t('back')}
            </button>
          </div>
        </>
      )}
    </section>
  );
}
