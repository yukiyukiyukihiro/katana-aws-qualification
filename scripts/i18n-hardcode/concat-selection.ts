import type { Ast, Binding, Origin, Path, Source } from './ast.ts';
import {
  argumentLength,
  type ConcatArgument,
  type ConcatSelection,
  concatOffset,
} from './concat-index.ts';

export function knownConcatSelection(
  source: Source,
  receiver: Ast | undefined,
  argumentsList: Ast[],
  path: Path,
  environment: Map<string, Binding[]>,
): ConcatSelection | undefined {
  const offset = concatOffset(source, receiver, path, environment);
  if (!offset) return undefined;
  if (offset.index < offset.receiverLength) return { receiver: true, arguments: [] };
  let relative = offset.relative;
  for (const argument of argumentsList) {
    const shape = argumentLength(source, argument, environment);
    if (!shape) return undefined;
    if (relative < shape.length)
      return {
        receiver: false,
        arguments: [
          { node: argument, path: shape.array ? [String(relative), ...path.slice(1)] : path.slice(1) },
        ],
      };
    relative -= shape.length;
  }
  return { receiver: false, arguments: [] };
}

export function selectedConcatOrigins(
  selection: ConcatSelection | undefined,
  receiver: Ast | undefined,
  path: Path,
  recur: (node: Ast | undefined, path: Path) => Origin[],
): Origin[] | undefined {
  if (!selection) return undefined;
  return [
    ...(selection.receiver ? recur(receiver, path) : []),
    ...selection.arguments.flatMap((argument: ConcatArgument) => recur(argument.node, argument.path)),
  ];
}
