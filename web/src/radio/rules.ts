import { IllegalAction, type Rules, type RulesResult } from '../minigames/rules';
import { Prng } from '../rules/prng';

/**
 * specs/radio.md, version 1: the radio sequencer (P0, module `radio`). One `bar` action writes the
 * next bar of the tuned station: drum step masks, bass and lead notes and the pad chord, as
 * semitones above the station's `root`. Sound is P2 (synth.ts).
 */

/** Steps per bar (sixteenth notes in 4/4). */
export const radioSteps = 16;

/** Layer bits of `mask` (spec "Vrstvy"). */
export const RadioLayer = { kick: 1, clap: 2, hat: 4, bass: 8, pad: 16, lead: 32 } as const;

/** Generation rules of one station (the P0 part of `radio.stations.<id>` in tuning). */
export interface RadioStationRules {
  scale: number[];
  degrees: number[];
  keys: number[];
  phrase: number;
  form: number[];
  fill: number[];
  kick: number[];
  clap: number[];
  hat: number[];
  stab: number[];
  bass: number[];
  lead: number[];
  bassMoves: number[];
  leadTones: number[];
  padTones: number[];
}

export interface RadioConfig {
  stations: RadioStationRules[];
}

export interface RadioState {
  station: number;
  bar: number;
  key: number;
  prog: number[];
  kickPat: number;
  clapPat: number;
  hatPat: number;
  stabPat: number;
  bassPat: number[];
  leadPat: number[];
  mask: number;
  chord: number;
  kick: number;
  clap: number;
  hat: number;
  stab: number;
  bass: number[];
  lead: number[];
  pad: number[];
  rng: number;
}

export type RadioAction = { by: 'player'; op: 'bar' } | { by: 'player'; op: 'tune'; station: number };

const rests = (): number[] => new Array<number>(radioSteps).fill(-1);

/** Semitones of scale degree d ≥ 0: scale[d mod L] + 12·floor(d / L). */
export function radioSemi(scale: readonly number[], d: number): number {
  const l = scale.length;
  return (scale[d % l] as number) + 12 * Math.floor(d / l);
}

function draw(r: Prng, p: readonly number[]): number {
  let m = 0;
  for (let i = 0; i < radioSteps; i++) if (r.nextInt(100) < (p[i] as number)) m |= 1 << i;
  return m;
}

function notes(r: Prng, p: readonly number[], moves: readonly number[]): number[] {
  const out = rests();
  for (let i = 0; i < radioSteps; i++) if (r.nextInt(100) < (p[i] as number)) out[i] = moves[r.nextInt(moves.length)] as number;
  return out;
}

function validStation(s: RadioStationRules): boolean {
  const ok16 = (a: unknown) => Array.isArray(a) && a.length === radioSteps;
  const nonEmpty = (a: unknown) => Array.isArray(a) && a.length > 0;
  return (
    Number.isInteger(s.phrase) && s.phrase >= 1 &&
    [s.kick, s.clap, s.hat, s.stab, s.bass, s.lead].every(ok16) &&
    [s.scale, s.degrees, s.keys, s.form, s.bassMoves, s.leadTones, s.padTones].every(nonEmpty) &&
    [s.degrees, s.bassMoves, s.leadTones, s.padTones].every((a) => a.every((x) => Number.isInteger(x) && x >= 0)) &&
    s.fill.every((i) => Number.isInteger(i) && i >= 0 && i < radioSteps)
  );
}

export class RadioRules implements Rules<RadioState, RadioAction, RulesResult, RadioConfig> {
  readonly id = 'radio';
  readonly specVersion = 1;
  private cfg: RadioConfig | null = null;

  get config(): RadioConfig {
    if (!this.cfg) throw new Error('radio: init first');
    return this.cfg;
  }

  init(config: RadioConfig, seed: number): RadioState {
    if (!config.stations.length || !config.stations.every(validStation)) throw new Error('radio: bad config');
    this.cfg = config;
    return {
      station: 0, bar: 0, key: 0, prog: [0, 0, 0, 0], kickPat: 0, clapPat: 0, hatPat: 0, stabPat: 0, bassPat: rests(), leadPat: rests(),
      mask: 0, chord: 0, kick: 0, clap: 0, hat: 0, stab: 0, bass: rests(), lead: rests(), pad: [], rng: new Prng(seed).state,
    };
  }

  legalActions(_s: RadioState): RadioAction[] {
    return [{ by: 'player', op: 'bar' }, ...this.config.stations.map((_, station) => ({ by: 'player' as const, op: 'tune' as const, station }))];
  }

  apply(state: RadioState, a: RadioAction): RadioState {
    if (a.by !== 'player') throw new IllegalAction(this.id, a);
    if (a.op === 'tune') {
      const n = a.station;
      if (!Number.isInteger(n) || n < 0 || n >= this.config.stations.length) throw new IllegalAction(this.id, a);
      // Tuning in joins the song at a random section, in a random key (a station is always on air).
      const st = this.config.stations[n] as RadioStationRules;
      const r = new Prng(state.rng);
      const key = st.keys[r.nextInt(st.keys.length)] as number;
      const bar = st.phrase * r.nextInt(st.form.length);
      return {
        ...state, station: n, bar, key, mask: 0, chord: 0, kick: 0, clap: 0, hat: 0, stab: 0, bass: rests(), lead: rests(), pad: [], rng: r.state,
      };
    }
    if (a.op !== 'bar') throw new IllegalAction(this.id, a);
    const st = this.config.stations[state.station] as RadioStationRules;
    const s: RadioState = { ...state, prog: [...state.prog], bassPat: [...state.bassPat], leadPat: [...state.leadPat] };
    const r = new Prng(s.rng);
    const n = s.bar % st.phrase;
    const sec = Math.floor(s.bar / st.phrase);
    if (n === 0) {
      if (sec % st.form.length === 0) s.key = st.keys[r.nextInt(st.keys.length)] as number;
      s.prog[0] = st.degrees[0] as number;
      for (let k = 1; k < 4; k++) s.prog[k] = st.degrees[r.nextInt(st.degrees.length)] as number;
      s.kickPat = draw(r, st.kick);
      s.clapPat = draw(r, st.clap);
      s.hatPat = draw(r, st.hat);
      s.stabPat = draw(r, st.stab);
      s.bassPat = notes(r, st.bass, st.bassMoves);
      s.leadPat = notes(r, st.lead, st.leadTones);
    }
    const c = s.prog[Math.floor((n * 4) / st.phrase)] as number;
    const semi = (d: number) => s.key + radioSemi(st.scale, c + d);
    s.mask = st.form[sec % st.form.length] as number;
    s.chord = semi(0);
    s.kick = s.kickPat;
    s.hat = s.hatPat;
    s.stab = s.stabPat;
    let fill = 0;
    if (n === st.phrase - 1) for (const i of st.fill) fill |= 1 << i;
    s.clap = s.clapPat | fill;
    s.bass = s.bassPat.map((d) => (d < 0 ? -1 : semi(d)));
    s.lead = s.leadPat.map((d) => (d < 0 ? -1 : semi(d)));
    s.pad = st.padTones.map(semi);
    s.bar += 1;
    s.rng = r.state;
    return s;
  }

  aiAction(): RadioAction {
    throw new Error('radio: no opponent');
  }

  result(_s: RadioState): RulesResult | null {
    return null;
  }
}
