import { usePreferences } from '../preferences';
import { deliveryOutcomeMessage } from './calendarConnectionOutcome';
import type { CalendarDeliveryOutcome } from './connectedCalendarClient';
import type { registrationSchedule } from './calendarRegistrationHelpers';
import type { previewPlanCalendar } from './calendarPreview';

export function CalendarRegistrationItems({
  review,
  results,
  schedule,
}: {
  review: ReturnType<typeof previewPlanCalendar>;
  results?: CalendarDeliveryOutcome[];
  schedule: NonNullable<ReturnType<typeof registrationSchedule>>;
}) {
  const { t } = usePreferences();
  return (
    <ul className="plan-calendar-items">
      {review.map(({ item, interval }) => {
        const result = results?.find(({ activityId }) => activityId === item.id);
        const when =
          interval.kind === 'timed'
            ? schedule.formatRange(interval.start, interval.end)
            : schedule.format(new Date(`${interval.start}T00:00:00Z`));
        return (
          <li key={item.id}>
            <strong>{item.title}</strong>
            <small>{when}</small>
            {result && <small role="status">{t(deliveryOutcomeMessage(result))}</small>}
          </li>
        );
      })}
    </ul>
  );
}
