import { existsSync, readdirSync } from 'node:fs';
import { readFile } from 'node:fs/promises';

const limit = 150;
const implementation =
  /\.(?:[cm]?[jt]sx?|css|toml|conf|html|ya?ml|sql|py|sh|bash|rs|swift|kt|vue|svelte|go|rb)$/iu;

export async function checkSourceLength(paths: string[]) {
  const violations: { path: string; lines: number }[] = [];
  for (const path of paths) {
    if (!implementation.test(path)) continue;
    const text = await readFile(path, 'utf8');
    const lines = text.split(/\r\n?|\n/u).length - Number(!text || /[\r\n]$/u.test(text));
    if (lines > limit) violations.push({ path, lines });
  }
  return violations;
}

type Violation = { path: string; lines: number };

export function classifyLengths(violations: Violation[], changed?: Set<string>) {
  const existing: Violation[] = [];
  const failures: Violation[] = [];
  for (const violation of violations) {
    if (
      changed &&
      /^supabase\/migrations\/[^/]+\.sql$/u.test(violation.path) &&
      !changed.has(violation.path)
    )
      existing.push(violation);
    else failures.push(violation);
  }
  return { existing, failures };
}

function pathsIn(text: string) {
  return text.split('\0').filter(Boolean);
}

function gitPaths(...args: string[]) {
  const result = Bun.spawnSync(['git', ...args, '-z']);
  if (!result.success) throw new Error(result.stderr.toString());
  return pathsIn(result.stdout.toString());
}

function bundleFiles(directory = ''): string[] {
  const paths: string[] = [];
  for (const entry of readdirSync(directory || '.', { withFileTypes: true })) {
    const path = directory ? `${directory}/${entry.name}` : entry.name;
    if (entry.isDirectory()) {
      // ソース配布にインストールされた依存と、ビルド・検査の出力を走査しない。
      if (entry.name === 'node_modules' || ['dist', 'test-results', '.vercel'].includes(path)) continue;
      paths.push(...bundleFiles(path));
    } else if (entry.isFile()) paths.push(path);
  }
  return paths;
}

function projectFiles() {
  // Git履歴がない配布環境では、移行SQLの差分判定はPR検査が担う。
  if (!existsSync('.git')) return { paths: bundleFiles(), changed: new Set<string>() };
  const additions = gitPaths('ls-files', '--others', '--exclude-standard');
  const deleted = new Set(gitPaths('ls-files', '--deleted'));
  const tracked = gitPaths('ls-files').filter((path) => !deleted.has(path));
  const changed = new Set([
    ...additions,
    ...gitPaths('diff', '--name-only', '--diff-filter=ACMRT', 'HEAD'),
  ]);
  return { paths: [...tracked, ...additions], changed };
}

async function inputs(args: string[]) {
  if (args.length === 1 && args[0] === '--project') return projectFiles();
  if (args.length && (args.length !== 2 || args[0] !== '--changes'))
    throw new Error('Expected --project or --changes followed by a NUL-delimited path list');
  const paths = pathsIn(await Bun.stdin.text());
  const changed = args.length ? new Set(pathsIn(await readFile(args[1], 'utf8'))) : undefined;
  return { paths, changed };
}

if (import.meta.main) {
  const { paths, changed } = await inputs(Bun.argv.slice(2));
  if (!paths.some((path) => implementation.test(path)))
    throw new Error('No implementation files to check.');
  const inventory = new Set(paths);
  for (const path of changed ?? []) {
    if (implementation.test(path) && !inventory.has(path))
      throw new Error(`Missing changed source: ${path}`);
  }
  const { existing, failures } = classifyLengths(await checkSourceLength(paths), changed);
  for (const { path, lines } of existing) console.error(`Existing violation: ${path} (${lines} lines)`);
  console.log(
    `Inspected ${paths.length} paths, ${existing.length} existing and ${failures.length} blocking violations`,
  );
  for (const { path, lines } of failures) console.error(`${path}: ${lines} lines (limit ${limit})`);
  if (failures.length) process.exitCode = 1;
}
