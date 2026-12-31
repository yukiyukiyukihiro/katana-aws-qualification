import type { Plugin } from 'vite';

type Chunk = {
  fileName: string;
  code: string;
  isEntry: boolean;
  imports: string[];
  moduleIds: string[];
};

const maxBytes = 500_000;
const deferredData =
  /(?:^|\/)src\/(?:locales\/[^/]+|glossary-terms|applied\/content[^/]*|fundamentals\/delivery\/(?:legacy|compatibility)RecordAssets)\.json$/;

export function checkClientChunks(chunks: Chunk[]) {
  const byFile = new Map(chunks.map((chunk) => [chunk.fileName, chunk]));
  for (const { fileName, code } of chunks) {
    const bytes = Buffer.byteLength(code);
    if (bytes > maxBytes) throw new Error(`${fileName}: ${bytes} bytes exceeds ${maxBytes}`);
  }

  // 別ファイルに分かれても、静的 import 経由で初回に全件取得すると効果がない。
  const initial = new Set(chunks.filter((chunk) => chunk.isEntry));
  for (const { imports, moduleIds } of initial) {
    const eager = moduleIds.find((id) => deferredData.test(id.replaceAll('\\', '/')));
    if (eager) throw new Error(`Unexpected initial import: ${eager}`);
    for (const file of imports) {
      const dependency = byFile.get(file);
      if (dependency) initial.add(dependency);
    }
  }
}

export const clientChunkCheck: Plugin = {
  name: 'check-client-chunks',
  apply: 'build',
  enforce: 'post',
  generateBundle(_, bundle) {
    checkClientChunks(Object.values(bundle).filter((item) => item.type === 'chunk'));
  },
};
