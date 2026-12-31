export const scenarios = {
  one: [
    {
      provider: 'google',
      available: true,
      connected: true,
      connection: { connectionId: 'g', revision: 1 },
    },
    { provider: 'outlook', available: true, connected: false },
  ],
  google: [
    {
      provider: 'google',
      available: true,
      connected: true,
      connection: { connectionId: 'g', revision: 1 },
    },
    {
      provider: 'outlook',
      available: true,
      connected: true,
      connection: { connectionId: 'o', revision: 1 },
    },
  ],
  github: [
    { provider: 'google', available: true, connected: false },
    { provider: 'outlook', available: true, connected: false },
  ],
  multiple: [
    {
      provider: 'google',
      available: true,
      connected: true,
      connection: { connectionId: 'g', revision: 1 },
    },
    { provider: 'outlook', available: true, connected: false },
  ],
  retry: [
    {
      provider: 'google',
      available: true,
      connected: true,
      connection: { connectionId: 'g', revision: 1 },
    },
    { provider: 'outlook', available: true, connected: false },
  ],
  reauth: [
    {
      provider: 'google',
      available: true,
      connected: true,
      reauthorization: true,
      connection: { connectionId: 'g', revision: 1 },
    },
    { provider: 'outlook', available: true, connected: false },
  ],
  ownerReauth: [
    {
      provider: 'google',
      available: true,
      connected: false,
      reauthorization: true,
      retained: { connectionId: 'g', revision: 2 },
    },
    { provider: 'outlook', available: false, connected: false },
  ],
  stale: [
    {
      provider: 'google',
      available: true,
      connected: true,
      connection: { connectionId: 'g', revision: 1 },
    },
    { provider: 'outlook', available: true, connected: false },
  ],
} as const;
export type Scenario = keyof typeof scenarios | 'stale-missing' | 'stale-multiple';
