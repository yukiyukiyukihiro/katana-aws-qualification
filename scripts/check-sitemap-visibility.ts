import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { localePath, locales } from '../src/locales.ts';
import {
  accountPages,
  canonicalPage,
  privateLessonPages,
  publishedPages,
  searchIndexablePages,
} from '../src/routes.ts';

const origin = 'https://kaq.katana-projects.org';
const sitemap = await readFile('dist/sitemap.xml', 'utf8');
const actual = [...sitemap.matchAll(/<loc>([^<]+)<\/loc>/gu)].map(([, url]) => url).sort();
const expected = locales
  .flatMap((locale) => searchIndexablePages.map((page) => `${origin}${localePath(locale, page)}`))
  .sort();
assert.deepEqual(actual, expected, 'sitemap must contain only public overview URLs');

for (const locale of locales) {
  const links = new Map<string, string[]>();
  for (const page of publishedPages) {
    const html = await readFile(join('dist', localePath(locale, page), 'index.html'), 'utf8');
    const path = localePath(locale, page);
    const target = canonicalPage(page);
    if (target !== page) {
      const targetPath = localePath(locale, target);
      assert(searchIndexablePages.includes(target) && !searchIndexablePages.includes(page), path);
      assert(!sitemap.includes(`<loc>${origin}${path}</loc>`), path);
      const guide = await readFile(join('dist', targetPath, 'index.html'), 'utf8');
      assert(html.includes(`<link rel="canonical" href="${origin}${targetPath}">`), path);
      assert.equal(
        html.match(/<main[\s\S]*?<\/main>/u)?.[0],
        guide.match(/<main[\s\S]*?<\/main>/u)?.[0],
        path,
      );
      for (const language of [...locales, 'x-default'] as const) {
        const href = localePath(language === 'x-default' ? 'en' : language, target);
        assert(html.includes(`hreflang="${language}" href="${origin}${href}"`), path);
      }
      continue;
    }
    if (searchIndexablePages.includes(page)) {
      assert(html.includes(`<link rel="canonical" href="${origin}${path}">`), path);
      assert(html.includes(`hreflang="${locale}"`), path);
      assert(!/name="robots" content="noindex/.test(html), path);
      assert(/<h1\b[^>]*>[\s\S]+?<\/h1>/u.test(html), path);
      links.set(
        path,
        [...html.matchAll(/<a\b[^>]* href="([^"#]+)[^"]*"/gu)].map(([, href]) => href),
      );

      continue;
    }
    assert(html.includes('<meta name="robots" content="noindex, follow">'), path);
    assert(!html.includes('rel="canonical"') && !html.includes('hreflang='), path);
    assert(!sitemap.includes(`<loc>${origin}${path}</loc>`), path);
  }
  const seen = new Set([localePath(locale)]);
  for (const from of seen) {
    for (const href of links.get(from) ?? []) if (links.has(href)) seen.add(href);
  }
  assert.deepEqual([...seen].sort(), [...links.keys()].sort(), `${locale}: unreachable public pages`);
  for (const page of [...accountPages, ...privateLessonPages]) {
    const path = localePath(locale, page);
    const html = await readFile(join('dist', path, 'index.html'), 'utf8');
    assert(html.includes('name="robots" content="noindex, nofollow"'), path);
    assert(!html.includes('rel="canonical"') && !sitemap.includes(`<loc>${origin}${path}</loc>`), path);
  }
}

console.log(`Validated public sitemap and noindex boundaries in ${locales.length} locales`);
