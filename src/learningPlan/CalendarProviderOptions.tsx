import { usePreferences } from '../preferences';
import { CalendarProviderButton } from './CalendarProviderButton';
import type { CalendarDestination, DestinationAvailability } from './connectedCalendarResponse';

type Props = {
  primary?: DestinationAvailability;
  secondary: DestinationAvailability[];
  unavailableGoogle?: DestinationAvailability;
  selected?: CalendarDestination;
  onList(provider: CalendarDestination): void;
  onConnect(provider: CalendarDestination, forceConsent?: boolean): void;
};

export function CalendarProviderOptions({
  primary,
  secondary,
  unavailableGoogle,
  selected,
  onList,
  onConnect,
}: Props) {
  const { t } = usePreferences();
  const alternatives = secondary.map((entry) => (
    <span key={entry.provider}>
      <CalendarProviderButton entry={entry} onList={onList} onConnect={onConnect} />
    </span>
  ));
  return (
    <>
      {primary && (
        <div className="plan-calendar-primary">
          {selected !== primary.provider && (
            <CalendarProviderButton entry={primary} primary onList={onList} onConnect={onConnect} />
          )}
        </div>
      )}
      {secondary.length > 0 &&
        (primary ? (
          <details className="plan-calendar-secondary">
            <summary>{t('learningPlanCalendarOtherProviders')}</summary>
            <div className="layout-stack">{alternatives}</div>
          </details>
        ) : (
          <div className="plan-calendar-selection">{alternatives}</div>
        ))}
      {unavailableGoogle && (
        <div className="plan-calendar-primary">
          <CalendarProviderButton entry={unavailableGoogle} onList={onList} onConnect={onConnect} />
        </div>
      )}
    </>
  );
}
