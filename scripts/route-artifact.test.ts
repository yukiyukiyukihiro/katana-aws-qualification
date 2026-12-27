import { expect, test } from 'bun:test';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

test('a missing sitemap cannot pass the published lesson checks', async () => {
  const cwd = await mkdtemp(join(tmpdir(), 'kaq-route-'));
  try {
    const result = Bun.spawnSync(
      [process.execPath, join(import.meta.dir, 'fundamentals-route-build.ts')],
      { cwd },
    );
    expect(result.exitCode).not.toBe(0);
    expect(result.stderr.toString()).toContain('sitemap.xml');
  } finally {
    await rm(cwd, { recursive: true });
  }
});
