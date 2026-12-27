import { useAccount } from '../../auth/AuthContext';
import { SlideAccountStatus } from '../SlideAccountStatus';
import { appliedServiceLessonRecordKey } from './record';
import { ServiceLessonSession } from './ServiceLessonSession';
import type { ServiceLessonSlideProps } from './types';

export function ServiceLessonSlides(props: ServiceLessonSlideProps) {
  const { state } = useAccount();
  if (state.status === 'error' || state.status === 'loading') {
    return (
      <SlideAccountStatus status={state.status} articleHref={props.articleHref} locale={props.locale} />
    );
  }
  const accountId = state.account?.id;
  const storageKey = appliedServiceLessonRecordKey(
    props.lesson.id,
    accountId ? { kind: 'member', userId: accountId } : { kind: 'guest' },
  );
  return (
    <ServiceLessonSession {...props} key={storageKey} accountId={accountId} storageKey={storageKey} />
  );
}
