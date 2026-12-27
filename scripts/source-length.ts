import { readFile } from 'node:fs/promises';

const implementation = /\.(?:[cm]?[jt]sx?|css|html|ya?ml|sql|py|sh|bash|rs|swift|kt|vue|svelte|go|rb)$/u;

export async function checkSourceLength(paths: string[]) {
  const violations: { path: string; lines: number }[] = [];
  for (const path of paths) {
    if (!implementation.test(path)) continue;
    const text = await readFile(path, 'utf8');
    const lines = text.split(/\r\n?|\n/u).length - Number(!text || /[\r\n]$/u.test(text));
    if (lines > 200) violations.push({ path, lines });
  }
  return violations;
}

type Violation = { path: string; lines: number };

export function classifyLengths(violations: Violation[], changed?: Set<string>) {
  const existing: Violation[] = [];
  const failures: Violation[] = [];
  for (const violation of violations) {
    if (changed && !changed.has(violation.path)) existing.push(violation);
    else failures.push(violation);
  }
  return { existing, failures };
}

if (import.meta.main) {
  const paths = (await Bun.stdin.text()).split('\0').filter(Boolean);
  if (!paths.length) throw new Error('No input paths to check.');
  const args = Bun.argv.slice(2);
  if (args.length && (args.length !== 2 || args[0] !== '--changes'))
    throw new Error('Expected --changes followed by a NUL-delimited path list');
  const changed = args.length
    ? new Set((await readFile(args[1], 'utf8')).split('\0').filter(Boolean))
    : undefined;
  const { existing, failures } = classifyLengths(await checkSourceLength(paths), changed);
  for (const { path, lines } of existing) console.error(`Existing violation: ${path} (${lines} lines)`);
  console.log(
    `Inspected ${paths.length} paths, ${existing.length} existing and ${failures.length} blocking violations`,
  );
  for (const { path, lines } of failures) console.error(`${path}: ${lines} lines (limit 200)`);
  if (failures.length) process.exitCode = 1;
}
