import { expect, test } from 'bun:test';
import { readAnnouncementPage } from '../src/announcements/announcementClient';

test('distinguishes an empty AWS feed from malformed pages and request errors', async () => {
  const empty = { entries: [], hasNext: false };
  expect(await readAnnouncementPage(Response.json(empty))).toEqual(empty);
  await expect(readAnnouncementPage(Response.json(empty, { status: 503 }))).rejects.toThrow('503');
  await expect(readAnnouncementPage(new Response('{'))).rejects.toThrow(SyntaxError);
  const valid = {
    tag: 'aws',
    title: 'News',
    publishedAt: '2026-12-01',
    href: 'https://aws.amazon.com/news/',
  };
  const result = { entries: [valid], hasNext: true };
  expect(await readAnnouncementPage(Response.json(result))).toEqual(result);
  for (const entry of [
    null,
    { ...valid, publishedAt: 'invalid' },
    { ...valid, href: 'file:///index' },
  ]) {
    await expect(readAnnouncementPage(Response.json({ ...empty, entries: [entry] }))).rejects.toThrow(
      'Invalid',
    );
  }
});
