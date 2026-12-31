export async function withFetchMock<T>(fetchMock: typeof fetch, action: () => Promise<T>) {
  const original = globalThis.fetch;
  globalThis.fetch = fetchMock;
  try {
    return await action();
  } finally {
    globalThis.fetch = original;
  }
}

export function memoryStorage(initial: Record<string, string> = {}): Storage {
  const values = new Map(Object.entries(initial));
  return {
    get length() {
      return values.size;
    },
    key: (index) => [...values.keys()][index] ?? null,
    getItem: (key) => values.get(key) ?? null,
    setItem: (key, value) => void values.set(key, value),
    removeItem: (key) => void values.delete(key),
    clear: () => values.clear(),
  };
}

export function rpcFixture(reply: (name: string, args: Record<string, unknown>) => unknown) {
  return {
    rpc: async <T>(name: string, args: Record<string, unknown>) => reply(name, args) as T,
    select: async <T>() => [] as T,
  };
}

export function memberRpcClient(values: unknown[]) {
  const calls: { args: Record<string, unknown>; name: string }[] = [];
  return {
    calls,
    ...rpcFixture((name, args) => {
      calls.push({ name, args });
      const value = values.shift();
      if (value instanceof Error) throw value;
      return value;
    }),
  };
}
