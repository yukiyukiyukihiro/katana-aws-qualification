import { useEffect, useState } from 'react';
import { readAnnouncementPage } from './announcementClient';
import { announcementPaginationState } from './announcementPagination';
import type { Announcement, AwsAnnouncementPage } from './announcementTypes';

export function useAnnouncementPages(
  query: string,
  page: number,
  pickedOnly: boolean,
  merge: (pages: AwsAnnouncementPage[]) => Announcement[],
) {
  const [result, setResult] = useState<{
    query: string;
    pages: AwsAnnouncementPage[];
    failedAtPage?: number;
  }>();
  const current = result?.query === query ? result : undefined;
  const pages = current?.pages ?? [];
  const failedAtPage = current?.failedAtPage;
  const merged = merge(pages);
  const pagination = announcementPaginationState({
    pickedOnly,
    page,
    pages,
    failedAtPage,
    mergedLength: merged.length,
  });
  useEffect(() => {
    if (!pagination.requestNeeded) return;
    const controller = new AbortController();
    void fetch(`/api/aws-announcements/?${query}&page=${pagination.requestPage}`, {
      signal: controller.signal,
    })
      .then(readAnnouncementPage)
      .then(
        (data) => {
          if (controller.signal.aborted) return;
          setResult((previous) => {
            const pages = previous?.query === query ? [...previous.pages] : [];
            pages[pagination.requestPage] = data;
            return { query, pages };
          });
        },
        () => {
          if (controller.signal.aborted) return;
          setResult((previous) => ({
            query,
            pages: previous?.query === query ? previous.pages : [],
            failedAtPage: page,
          }));
        },
      );
    return () => controller.abort();
  }, [query, page, pagination.requestPage, pagination.requestNeeded]);
  const clearFailure = () =>
    setResult((previous) =>
      previous?.query === query ? { ...previous, failedAtPage: undefined } : previous,
    );

  return { pagination, failedAtPage, clearFailure, merged };
}
