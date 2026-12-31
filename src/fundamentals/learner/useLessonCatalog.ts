import { useEffect, useRef, useState } from 'react';
import { guestProgressConsentKey } from '../../progress/guest';
import type { DeliveryIndexAsset } from '../delivery/artifactTypes';
import type { ArchivedLessonRecord } from '../state/archivedRecords';
import { guestLessonPrefix } from '../state/guestStorage';
import type { LessonSummary } from '../state/memberTypes';
import type { LessonServices } from '../state/services';
import type { Locale } from '../../locales';

export function useLessonCatalog(services: LessonServices, locale: Locale) {
  const [index, setIndex] = useState<DeliveryIndexAsset>();
  const [summaries, setSummaries] = useState<LessonSummary[]>([]);
  const [loading, setLoading] = useState(true);
  const [failed, setFailed] = useState(false);
  const [summaryFailed, setSummaryFailed] = useState(false);
  const [reloadToken, setReloadToken] = useState(0);
  const requestVersion = useRef(0);
  const [history, setHistory] = useState<{
    services: LessonServices;
    locale: typeof locale;
    request: number;
    records?: ArchivedLessonRecord[];
  }>();
  const currentHistory =
    history?.services === services && history.locale === locale && history.request === reloadToken
      ? history
      : undefined;
  useEffect(() => {
    let current = true;
    void services.archivedRecords(locale).then(
      (records) => {
        if (current) setHistory({ services, locale, request: reloadToken, records });
      },
      () => {
        if (current) setHistory({ services, locale, request: reloadToken });
      },
    );
    return () => {
      current = false;
    };
  }, [services, locale, reloadToken]);
  useEffect(() => {
    let current = true;
    const request = reloadToken + requestVersion.current + 1;
    requestVersion.current = request;
    setLoading(true);
    setFailed(false);
    setSummaryFailed(false);
    setIndex(undefined);
    void services.assets
      .index(locale)
      .then(async (nextIndex) => {
        if (current && requestVersion.current === request) setIndex(nextIndex);
        try {
          const nextSummaries = await services.summaries();
          if (current && requestVersion.current === request) setSummaries(nextSummaries);
        } catch {
          if (current && requestVersion.current === request) setSummaryFailed(true);
        }
      })
      .catch(() => {
        if (current && requestVersion.current === request) setFailed(true);
      })
      .finally(() => {
        if (current && requestVersion.current === request) setLoading(false);
      });
    const refresh = () => setReloadToken((value) => value + 1);
    const unsubscribe = services.guest?.subscribe(refresh);
    const onStorage = (event: StorageEvent) => {
      if (event.key === null) {
        services.guest?.clearMemory();
      } else if (event.key.startsWith(guestLessonPrefix)) {
        if (event.newValue === null) services.guest?.clearMemory(event.key);
        else refresh();
      } else if (event.key === guestProgressConsentKey) {
        refresh();
      } else if (event.key.startsWith('katana.fundamentals-outbox.v1.') && event.newValue === null) {
        refresh();
      }
    };
    window.addEventListener('storage', onStorage);
    return () => {
      current = false;
      unsubscribe?.();
      window.removeEventListener('storage', onStorage);
    };
  }, [services, locale, reloadToken]);
  return {
    index,
    summaries,
    loading,
    failed,
    summaryFailed,
    currentHistory,
    refresh: () => setReloadToken((value) => value + 1),
  };
}
