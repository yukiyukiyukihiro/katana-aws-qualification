import type { Path } from './ast.ts';

export type ObjectPath = { head: string; rest: Path; excluded: Set<string> };

export function splitObjectPath(path: Path): ObjectPath | undefined {
  let [head, ...rest] = path;
  const excluded = new Set<string>();
  while (head && typeof head !== 'string') {
    if (head.kind !== 'object-rest') return undefined;
    for (const field of head.excluded) excluded.add(field);
    [head, ...rest] = rest;
  }
  return typeof head === 'string' && head ? { head, rest, excluded } : undefined;
}
