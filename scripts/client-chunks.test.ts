import { expect, test } from 'bun:test';
import { checkClientChunks } from './client-chunks';

const main = { fileName: 'main.js', code: '', isEntry: true, imports: ['shared.js'], moduleIds: [] };
const shared = { ...main, fileName: 'shared.js', isEntry: false, imports: ['main.js'] };
const dictionary = { ...shared, fileName: 'ja.js', imports: [], moduleIds: ['/src/locales/ja.json'] };

test('counts minified UTF-8 bytes, including deferred chunks, at the Vite warning boundary', () => {
  const code = `${'あ'.repeat(166666)}ab`;
  checkClientChunks([main, shared, { ...dictionary, code }]);
  expect(() => checkClientChunks([main, shared, { ...dictionary, code: `${code}x` }])).toThrow(
    'ja.js: 500001 bytes',
  );
});

test('detects eager data through shared chunks and terminates on cycles', () => {
  checkClientChunks([main, shared, dictionary]);
  expect(() => checkClientChunks([main, { ...shared, imports: ['ja.js'] }, dictionary])).toThrow(
    'Unexpected initial import: /src/locales/ja.json',
  );
});
