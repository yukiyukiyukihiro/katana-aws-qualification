import { use } from 'react';
import type { Locale } from './locales';
import type { Message } from './messages';

type Dictionary = Record<Message, string>;
const ready = new Map<Locale, Dictionary>();
type Load = { attempt?: object; pending: Promise<Dictionary | undefined> };
const loads = new Map<Locale, Load>();

// 静的ページの生成では全言語を同期参照する。ブラウザでは選択中の辞書だけを先に確定する。
export function useDictionary(locale: Locale, attempt?: object) {
  // Suspense による再描画では同じ Promise を使い、選び直したときだけ取得をやり直す。
  let load = loads.get(locale);
  if (!load || (attempt && load.attempt !== attempt && !ready.has(locale))) {
    const pending = import(`./locales/${locale}.json`).then(
      ({ default: dictionary }: { default: Dictionary }) => {
        ready.set(locale, dictionary);
        return dictionary;
      },
      (error: unknown) => {
        console.error(error);
        return undefined;
      },
    );
    load = { attempt, pending };
    loads.set(locale, load);
  }
  return use(load.pending);
}

export function dictionaryFor(locale: Locale) {
  const dictionary = ready.get(locale);
  if (!dictionary) throw new Error(`Dictionary not loaded: ${locale}`);
  return dictionary;
}
