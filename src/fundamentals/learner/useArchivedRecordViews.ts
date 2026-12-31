import { useEffect, useState } from 'react';
import type { Locale } from '../../locales';
import type { DeliveryIndexAsset } from '../delivery/artifactTypes';
import type { ArchivedLessonRecord } from '../state/archivedRecords';
import type { LessonServices } from '../state/services';

type ArchivedRecordView = {
  currentUnit?: DeliveryIndexAsset['units'][number];
  resumeAvailable: boolean;
  record: ArchivedLessonRecord;
};

export function useArchivedRecordViews(
  services: LessonServices,
  index: DeliveryIndexAsset,
  archived: ArchivedLessonRecord[] | undefined,
  locale: Locale,
) {
  const [loaded, setLoaded] = useState<{
    source: ArchivedLessonRecord[];
    records: ArchivedRecordView[];
  }>();
  useEffect(() => {
    if (!archived) return;
    let current = true;
    const currentUnits = new Map(index.units.map((unit) => [unit.unitId, unit]));
    const views = archived.map(async (record) => {
      const currentUnit = currentUnits.get(record.unit.unitId);
      try {
        await services.assets.unit(record.unit.unitId, record.unit.contentVersion, locale);
        return { record, currentUnit, resumeAvailable: true };
      } catch {
        return { record, currentUnit, resumeAvailable: false };
      }
    });
    void Promise.all(views).then((records) => {
      if (current) setLoaded({ source: archived, records });
    });
    return () => {
      current = false;
    };
  }, [services, locale, index, archived]);
  return loaded && loaded.source === archived ? loaded.records : [];
}
