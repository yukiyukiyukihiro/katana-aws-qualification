import type { Locale } from '../locales.ts';
import ordersApiLatency from './content.json' with { type: 'json' };
import checkoutDeploymentRecovery from './content-checkout-deployment-recovery.json' with {
  type: 'json',
};
import privateAppS3 from './content-private-app-s3.json' with { type: 'json' };
import resourcesSource from './resources.json' with { type: 'json' };
import type { AppliedCaseContent } from './types.ts';

type AppliedResource = { glossaryTerms: string[] };
const appliedContent = {
  'orders-api-latency': ordersApiLatency,
  'private-app-s3': privateAppS3,
  'checkout-deployment-recovery': checkoutDeploymentRecovery,
} as unknown as Record<string, Record<Locale, AppliedCaseContent>>;
const appliedResources = resourcesSource as Record<string, AppliedResource>;

export function appliedContentFor(locale: Locale, caseId: string): AppliedCaseContent {
  const content = appliedContent[caseId]?.[locale];
  if (!content || content.id !== caseId) throw new Error(`Missing applied content: ${locale}/${caseId}`);
  return content;
}

export function appliedResourcesFor(caseId: string) {
  const resource = appliedResources[caseId];
  if (!resource) throw new Error(`Missing applied resources: ${caseId}`);
  return resource;
}
