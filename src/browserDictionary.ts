import { use } from 'react';
import type { Locale } from './locales';
import type { Message } from './messages';

type Dictionary = Record<Message, string>;
const ready = new Map<Locale, Dictionary>();
const loads = new Map<Locale, Promise<Dictionary | undefined>>();

// 静的ページの生成では全言語を同期参照する。ブラウザでは選択中の辞書だけを先に確定する。
export function useDictionary(locale: Locale) {
  let pending = loads.get(locale);
  if (!pending) {
    pending = import(`./locales/${locale}.json`).then(
      ({ default: dictionary }: { default: Dictionary }) => {
        ready.set(locale, dictionary);
        return dictionary;
      },
      (error: unknown) => {
        console.error(error);
        return undefined;
      },
    );
    loads.set(locale, pending);
  }
  return use(pending);
}

export function dictionaryFor(locale: Locale) {
  const dictionary = ready.get(locale);
  if (!dictionary) throw new Error(`Dictionary not loaded: ${locale}`);
  return dictionary;
}
