// 表示内容または主要なリンクを改訂した日だけを記録し、再ビルドでは更新しない。
const revised = new Map([
  ['', '2026-12-29'],
  ['study', '2026-12-29'],
  ['glossary', '2026-12-29'],
  ['privacy', '2026-12-29'],
]);

export function sitemapEntry(url: string, page: string) {
  const date = revised.get(page);
  const lastmod = date ? `<lastmod>${date}</lastmod>` : '';
  return `  <url><loc>${url}</loc>${lastmod}</url>`;
}
