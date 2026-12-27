import { expect, test } from 'bun:test';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { checkSourceLength, classifyLengths } from './source-length';

test('counts physical lines in code, tests, styles and database changes', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'kaq-length-'));
  try {
    for (const name of ['component.tsx', 'theme.css', 'unit.test.ts', 'check.py', 'change.sql']) {
      const path = join(dir, name);
      await writeFile(path, '\r\n'.repeat(200));
      expect(await checkSourceLength([path])).toEqual([]);
      await writeFile(path, `${'\n'.repeat(200)}x`);
      expect(await checkSourceLength([path])).toEqual([{ path, lines: 201 }]);
    }
    await expect(checkSourceLength([join(dir, 'missing.ts')])).rejects.toThrow('ENOENT');
  } finally {
    await rm(dir, { recursive: true });
  }
});

test('reports every existing violation and blocks any changed file including migrations', () => {
  const migration = { path: 'supabase/migrations/sample.sql', lines: 201 };
  const unit = { path: 'scripts/case.test.ts', lines: 240 };
  const violations = [migration, unit];
  expect(classifyLengths(violations).failures).toEqual(violations);
  expect(classifyLengths(violations, new Set([migration.path]))).toEqual({
    failures: [migration],
    existing: [unit],
  });
});
