import type { Locale } from '../locales.ts';
import { locales } from '../locales.ts';
import catalogSource from './catalog.json' with { type: 'json' };

export type AppliedPrerequisite = { slug: string; title: string };
export type AppliedCaseCatalog = {
  title: string;
  description: string;
  prerequisites: AppliedPrerequisite[];
};

type AppliedCatalog = Record<
  Locale,
  { index: { title: string; description: string }; cases: Record<string, AppliedCaseCatalog> }
>;

export const appliedCatalog = catalogSource as AppliedCatalog;

export const appliedCaseIds = Object.keys(appliedCatalog.en.cases);

export function assertAppliedCatalogParity() {
  const expected = appliedCaseIds.join(',');
  for (const locale of locales) {
    const actual = Object.keys(appliedCatalog[locale].cases).join(',');
    if (actual !== expected) throw new Error(`Applied case catalog differs for ${locale}: ${actual}`);
  }
}
