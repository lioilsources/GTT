import type { TuningRadioTalk } from '../gen/tuning';
import { RadioTalkRules, type RadioTalkState } from './talk';

/**
 * Host breaks of one city (specs/radiotalk.md "Ve hře"): the clips from assets/radio/talk.json
 * and the P0 order. Pure; the audio lives in index.ts.
 */
export interface TalkCity {
  lang: string;
  intros: string[];
  jokes: string[];
}

export interface TalkManifest {
  cities: Record<string, TalkCity>;
}

/** The city entry of a talk.json text, or null (unknown city, broken file, empty lists). */
export function talkCity(manifest: unknown, cityId: string): TalkCity | null {
  const m = manifest as Partial<TalkManifest> | null;
  const c = m?.cities?.[cityId];
  if (!c || !Array.isArray(c.intros) || !Array.isArray(c.jokes) || !c.intros.length || !c.jokes.length) return null;
  return c;
}

export class TalkSession {
  private readonly rules = new RadioTalkRules();
  private state: RadioTalkState;

  constructor(
    readonly city: TalkCity,
    t: TuningRadioTalk,
    seed: number,
  ) {
    this.state = this.rules.init({ jokes: city.jokes.length, intros: city.intros.length, every: t.everySongs }, seed);
  }

  /** A song ended: the clips of the break to play now (intro, joke), or null. */
  song(): [string, string] | null {
    this.state = this.rules.apply(this.state, { by: 'player', op: 'song' });
    const p = this.state.play;
    return p ? [this.city.intros[p.intro] as string, this.city.jokes[p.joke] as string] : null;
  }
}
