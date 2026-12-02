import { IllegalAction, type Rules, type RulesResult } from '../minigames/rules';
import { Prng } from '../rules/prng';

/**
 * specs/radiotalk.md, version 1: which host break comes after a song (P0, module `radiotalk`).
 * Jokes of a city go round in a shuffled order without repeats until all have played.
 */
export interface RadioTalkConfig {
  jokes: number;
  intros: number;
  every: number;
}

export interface RadioTalkState {
  songs: number;
  order: number[];
  pos: number;
  last: number;
  play: { intro: number; joke: number } | null;
  rng: number;
}

export type RadioTalkAction = { by: 'player'; op: 'song' };

export class RadioTalkRules implements Rules<RadioTalkState, RadioTalkAction, RulesResult, RadioTalkConfig> {
  readonly id = 'radiotalk';
  readonly specVersion = 1;
  private cfg: RadioTalkConfig | null = null;

  get config(): RadioTalkConfig {
    if (!this.cfg) throw new Error('radiotalk: init first');
    return this.cfg;
  }

  init(config: RadioTalkConfig, seed: number): RadioTalkState {
    const ok = (n: number) => Number.isInteger(n) && n >= 1;
    if (!ok(config.jokes) || !ok(config.intros) || !ok(config.every)) throw new Error('radiotalk: bad config');
    this.cfg = config;
    return { songs: 0, order: [], pos: 0, last: -1, play: null, rng: new Prng(seed).state };
  }

  legalActions(_s: RadioTalkState): RadioTalkAction[] {
    return [{ by: 'player', op: 'song' }];
  }

  apply(state: RadioTalkState, a: RadioTalkAction): RadioTalkState {
    if (a.by !== 'player' || a.op !== 'song') throw new IllegalAction(this.id, a);
    const c = this.config;
    const songs = state.songs + 1;
    if (songs < c.every) return { ...state, songs, play: null };
    const r = new Prng(state.rng);
    let order = state.order;
    let pos = state.pos;
    if (pos >= order.length) {
      order = r.shuffle(Array.from({ length: c.jokes }, (_, i) => i));
      if (c.jokes > 1 && order[0] === state.last) {
        const t = order[0] as number;
        order[0] = order[c.jokes - 1] as number;
        order[c.jokes - 1] = t;
      }
      pos = 0;
    }
    const joke = order[pos] as number;
    const intro = r.nextInt(c.intros);
    return { songs: 0, order: [...order], pos: pos + 1, last: joke, play: { intro, joke }, rng: r.state };
  }

  aiAction(): RadioTalkAction {
    throw new Error('radiotalk: no opponent');
  }

  result(_s: RadioTalkState): RulesResult | null {
    return null;
  }
}
