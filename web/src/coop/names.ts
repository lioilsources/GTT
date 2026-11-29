import { messages, type MessageKey } from '../gen/i18n';
import type { Name, NameWords } from './identity';

/** Names of Spolu (specs/coop.md "Totožnost a jméno"): word lists from i18n, composed by `coopName`. */

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

/** Word counts of the name lists (i18n coopAdj_<i>, coopNoun_<i>; every locale has the same keys). */
export function nameWords(numMax: number): NameWords {
  const m = messages.en as Record<string, string>;
  let adjectives = 0, nouns = 0;
  while (`coopAdj_${adjectives}` in m) adjectives++;
  while (`coopNoun_${nouns}` in m) nouns++;
  return { adjectives, nouns, numMax };
}

export function nameText(t: T, n: Name): string {
  return t('coopName', { adj: t(`coopAdj_${n.adj}` as MessageKey), noun: t(`coopNoun_${n.noun}` as MessageKey), num: n.num });
}
