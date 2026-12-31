import { expect, test } from 'bun:test';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { checkSourceLength, classifyLengths } from './source-length';

test('counts physical lines in code, tests, styles and database changes', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'kaq-length-'));
  try {
    for (const name of [
      'component.tsx',
      'theme.css',
      'unit.test.ts',
      'check.py',
      'change.sql',
      'app.js',
      'build.cjs',
      'job.yml',
      'view.html',
      'settings.toml',
      'gateway.conf',
      'test.sh',
      'types.d.ts',
    ]) {
      const path = join(dir, name);
      await writeFile(path, '\r\n'.repeat(150));
      expect(await checkSourceLength([path])).toEqual([]);
      await writeFile(path, `${'// code\n'.repeat(150)}\n`);
      expect(await checkSourceLength([path])).toEqual([{ path, lines: 151 }]);
      await writeFile(path, `${'\n'.repeat(150)}x`);
      expect(await checkSourceLength([path])).toEqual([{ path, lines: 151 }]);
    }
    await expect(checkSourceLength([join(dir, 'missing.ts')])).rejects.toThrow('ENOENT');
  } finally {
    await rm(dir, { recursive: true });
  }
});

test('reports every existing violation and blocks any changed file including migrations', () => {
  const migration = { path: 'supabase/migrations/sample.sql', lines: 151 };
  const unit = { path: 'scripts/case.test.ts', lines: 151 };
  const violations = [migration, unit];
  expect(classifyLengths(violations).failures).toEqual(violations);
  expect(classifyLengths(violations, new Set())).toEqual({ existing: [migration], failures: [unit] });
  expect(classifyLengths(violations, new Set([migration.path]))).toEqual({
    failures: violations,
    existing: [],
  });
});

function runLength(directory: string, args: string[], paths: string[] = []) {
  const command = join(import.meta.dir, 'source-length.ts');
  const result = Bun.spawnSync([process.execPath, command, ...args], {
    cwd: directory,
    stdin: new TextEncoder().encode(paths.join('\0')),
  });
  return { code: result.exitCode, output: result.stderr.toString() + result.stdout.toString() };
}

test('a source bundle without Git checks nested files, hidden workflows and new source directories', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'kaq-bundle-length-'));
  try {
    const paths = [
      '.github/workflows/a.yml',
      'calendar-authorization/return.html',
      'src/nested/a.ts',
      'new-dir/b.css',
      'root.py',
    ];
    for (const file of paths) await Bun.write(join(dir, file), '\n'.repeat(151));
    const { code, output } = runLength(dir, ['--project']);
    expect(code).toBe(1);
    for (const file of paths) expect(output).toContain(`${file}: 151 lines`);
  } finally {
    await rm(dir, { recursive: true });
  }
});

test('CI enforces the limit on added migrations and fails on incomplete inventories', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'kaq-changed-length-'));
  try {
    const path = 'supabase/migrations/example.sql';
    await Bun.write(join(dir, path), '\r'.repeat(151));
    await Bun.write(join(dir, 'ok.ts'), 'export const value = 1;');
    const command = ['--changes', 'changed'];
    await Bun.write(join(dir, 'changed'), '');
    const existing = runLength(dir, command, [path]);
    expect(existing.code, existing.output).toBe(0);
    expect(existing.output).toContain('1 existing');
    await Bun.write(join(dir, 'changed'), `${path}\0`);
    const added = runLength(dir, command, [path]);
    expect(added.code).toBe(1);
    expect(added.output).toContain('151 lines (limit 150)');
    const missing = runLength(dir, command, ['ok.ts']);
    expect(missing.code).toBe(1);
    expect(missing.output).toContain('Missing changed source');
  } finally {
    await rm(dir, { recursive: true });
  }
});
