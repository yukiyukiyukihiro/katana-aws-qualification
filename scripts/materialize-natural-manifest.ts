import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { updateContentPayloadManifest } from './content-translation-provenance';

async function readManifest(path: string): Promise<Record<string, unknown>> {
  try {
    return JSON.parse(await readFile(path, 'utf8')) as Record<string, unknown>;
  } catch (error) {
    if (error instanceof Error && 'code' in error && error.code === 'ENOENT') return {};
    throw error;
  }
}

export async function writePayloadManifest(root: string, path: string, value: unknown) {
  const manifestPath = join(root, 'payload-manifest.json');
  const manifest = (await readManifest(manifestPath)) as Record<string, string>;
  await writeFile(
    manifestPath,
    `${JSON.stringify(updateContentPayloadManifest(manifest, path, value), null, 2)}\n`,
  );
}

export async function writeManifestValue(root: string, filename: string, path: string, value: unknown) {
  const manifestPath = join(root, filename);
  const manifest = await readManifest(manifestPath);
  await writeFile(manifestPath, `${JSON.stringify({ ...manifest, [path]: value }, null, 2)}\n`);
}
