import type { Announcement, AwsAnnouncementPage } from './announcementTypes';

function isAwsEntry(entry: unknown): entry is Announcement {
  if (!entry || typeof entry !== 'object') return false;
  const item = entry as Record<string, unknown>;
  return (
    item.tag === 'aws' &&
    typeof item.title === 'string' &&
    item.title.trim().length > 0 &&
    typeof item.publishedAt === 'string' &&
    Number.isFinite(Date.parse(item.publishedAt)) &&
    typeof item.href === 'string' &&
    item.href.startsWith('https://aws.amazon.com/')
  );
}

export async function readAnnouncementPage(response: Response): Promise<AwsAnnouncementPage> {
  if (!response.ok) throw new Error(`Announcement request failed: ${response.status}`);
  const page: unknown = await response.json();
  if (
    !page ||
    typeof page !== 'object' ||
    !('entries' in page) ||
    !Array.isArray(page.entries) ||
    !page.entries.every(isAwsEntry) ||
    !('hasNext' in page) ||
    typeof page.hasNext !== 'boolean'
  )
    throw new Error('Invalid announcement page');
  return { entries: page.entries, hasNext: page.hasNext };
}
