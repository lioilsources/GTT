import type { Tuning } from '../gen/tuning';
import { IllegalAction, type Rules, type RulesResult } from '../minigames/rules';

/** specs/economy.md, version 6: loop reward, tow fee, police fine and Spolu rewards with daily caps, v3 thanks for a sign, v4 games together, v5 group photo at the meetup, v6 races (P0, integers only). */
export interface EconomyConfig {
  cash: number;
  base: number;
  enginePct: Record<string, number>;
  starPct: number[];
  scoreBands: number[];
  bandBonus: number[];
  firstBonus: number;
  firstMinStars: number;
  rewardBase: number;
  rewardPerMin: number;
  driveDmPerS: number;
  towFee: number;
  /** v2: Spolu rewards (economy.coop_*) and the saved caps state (missing = empty). */
  coopHighFive: number;
  coopConvoy: number;
  coopDuo: number;
  coopPairCap: number;
  coopDayCap: number;
  /** v3: thanks for a sign (missing = 0). */
  coopThanks?: number;
  /** v4: games together (missing = 0). */
  coopWin?: number;
  coopTeam?: number;
  coopArrive?: number;
  /** v5: group photo at the meetup, per other car and its cap (missing = 0). */
  coopMeetPerCar?: number;
  coopMeetCap?: number;
  coop?: EconomyCoop;
  /** v6: races (economy.race_*, missing = 0) and the saved day state (missing = empty). */
  raceBase?: number;
  racePlacePct?: number[];
  raceSoloPct?: number;
  raceFirstWin?: number;
  raceTakedown?: number;
  raceDayCap?: number;
  race?: EconomyRace;
}

/** Race money of one UTC day (specs/economy.md v6), kept outside the city save. */
export interface EconomyRace {
  day: number;
  total: number;
  won: boolean;
}

/** Spolu money of one UTC day (specs/economy.md v2), kept outside the city save. */
export interface EconomyCoop {
  day: number;
  total: number;
  pairs: Record<string, number>;
  duo: boolean;
}

export type CoopRewardKind = 'highfive' | 'convoy' | 'duo' | 'thanks' | 'win' | 'team' | 'arrive' | 'meet';

export interface EconomyLast {
  op: string;
  amount: number;
  base: number;
  trip: number;
  band: number;
  first: number;
}

export interface EconomyState {
  cash: number;
  earned: number;
  paid: number;
  last: EconomyLast;
  coop: EconomyCoop;
  race: EconomyRace;
}

export type EconomyAction =
  | { by: 'player'; op: 'reward'; engine: string; stars: number; score: number; first: boolean; driveDm: number; aborted: boolean }
  | { by: 'player'; op: 'tow' }
  | { by: 'player'; op: 'fine'; amount: number }
  | { by: 'player'; op: 'coop'; kind: CoopRewardKind; peer: string; day: number; cars?: number }
  | { by: 'player'; op: 'race'; place: number; finished: boolean; solo: boolean; takedowns: number; day: number };

const idiv = (a: number, b: number): number => Math.floor(a / b);
const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);
const emptyLast = (op = ''): EconomyLast => ({ op, amount: 0, base: 0, trip: 0, band: 0, first: 0 });
export const emptyCoop = (): EconomyCoop => ({ day: -1, total: 0, pairs: {}, duo: false });
const copyCoop = (c: EconomyCoop | undefined): EconomyCoop =>
  c ? { day: c.day, total: c.total, pairs: { ...c.pairs }, duo: c.duo } : emptyCoop();

export const emptyRace = (): EconomyRace => ({ day: -1, total: 0, won: false });
const copyRace = (r: EconomyRace | undefined): EconomyRace => (r ? { day: r.day, total: r.total, won: r.won } : emptyRace());

/** A saved race day state read back (localStorage `metropole:raceEco`): anything malformed is an empty one. */
export function readRace(v: unknown): EconomyRace {
  if (!v || typeof v !== 'object') return emptyRace();
  const o = v as Record<string, unknown>;
  if (!isInt(o['day']) || !isInt(o['total']) || typeof o['won'] !== 'boolean') return emptyRace();
  return { day: o['day'], total: Math.max(0, o['total']), won: o['won'] };
}

/** A saved caps state read back (localStorage): anything malformed is an empty one. */
export function readCoop(v: unknown): EconomyCoop {
  if (!v || typeof v !== 'object') return emptyCoop();
  const o = v as Record<string, unknown>;
  if (!isInt(o['day']) || !isInt(o['total']) || typeof o['duo'] !== 'boolean' || !o['pairs'] || typeof o['pairs'] !== 'object') return emptyCoop();
  const pairs: Record<string, number> = {};
  for (const [k, n] of Object.entries(o['pairs'] as Record<string, unknown>)) if (isInt(n) && n > 0) pairs[k] = n;
  return { day: o['day'], total: Math.max(0, o['total']), pairs, duo: o['duo'] };
}

/** Config from tuning (economy.* and the feed's trip money) with the current cash. */
export function economyConfig(t: Tuning, cash: number, coop?: EconomyCoop, race?: EconomyRace): EconomyConfig {
  const e = t.economy, f = t.feed;
  return {
    cash,
    base: e.base,
    enginePct: e.enginePct.toJson() as Record<string, number>,
    starPct: [...e.starPct],
    scoreBands: [...e.scoreBands],
    bandBonus: [...e.bandBonus],
    firstBonus: e.firstBonus,
    firstMinStars: e.firstMinStars,
    rewardBase: f.rewardBase,
    rewardPerMin: f.rewardPerMin,
    driveDmPerS: f.driveDmPerS,
    towFee: e.towFee,
    coopHighFive: e.coopHighfive,
    coopConvoy: e.coopConvoy,
    coopDuo: e.coopDuo,
    coopPairCap: e.coopPairCap,
    coopDayCap: e.coopDayCap,
    coopThanks: e.coopThanks,
    coopWin: e.coopWin,
    coopTeam: e.coopTeam,
    coopArrive: e.coopArrive,
    coopMeetPerCar: e.coopMeetPerCar,
    coopMeetCap: e.coopMeetCap,
    ...(coop ? { coop } : {}),
    raceBase: e.raceBase,
    racePlacePct: [...e.racePlacePct],
    raceSoloPct: e.raceSoloPct,
    raceFirstWin: e.raceFirstWin,
    raceTakedown: e.raceTakedown,
    raceDayCap: e.raceDayCap,
    ...(race ? { race } : {}),
  };
}

export class EconomyRules implements Rules<EconomyState, EconomyAction, RulesResult, EconomyConfig> {
  readonly id = 'economy';
  readonly specVersion = 6;
  private cfg: EconomyConfig | null = null;

  init(config: EconomyConfig, _seed = 0): EconomyState {
    this.cfg = config;
    return { cash: config.cash, earned: 0, paid: 0, last: emptyLast(), coop: copyCoop(config.coop), race: copyRace(config.race) };
  }

  private get c(): EconomyConfig {
    if (!this.cfg) throw new Error('economy: init first');
    return this.cfg;
  }

  /** The reward parts for a loop result (specs/economy.md "apply – reward"). */
  reward(a: { engine: string; stars: number; score: number; first: boolean; driveDm: number; aborted: boolean }): EconomyLast {
    const c = this.c;
    if (a.aborted || a.stars === 0) return emptyLast('reward');
    const sp = c.starPct[a.stars] ?? 0;
    const pct = Object.prototype.hasOwnProperty.call(c.enginePct, a.engine) ? c.enginePct[a.engine]! : 100;
    const base = idiv(idiv(c.base * pct, 100) * sp, 100);
    const trip = a.driveDm > 0 ? idiv((c.rewardBase + idiv(idiv(a.driveDm, c.driveDmPerS) * c.rewardPerMin, 60)) * sp, 100) : 0;
    const band = c.bandBonus[c.scoreBands.filter((b) => b <= a.score).length] ?? 0;
    const first = a.first && a.stars >= c.firstMinStars ? c.firstBonus : 0;
    return { op: 'reward', amount: base + trip + band + first, base, trip, band, first };
  }

  legalActions(_s: EconomyState): EconomyAction[] {
    return [{ by: 'player', op: 'tow' }];
  }

  apply(s: EconomyState, a: EconomyAction): EconomyState {
    if (a.by !== 'player') throw new IllegalAction(this.id, a);
    switch (a.op) {
      case 'reward': {
        if (!isInt(a.stars) || a.stars < 0 || a.stars > 3 || !isInt(a.score) || !isInt(a.driveDm) || a.driveDm < 0 ||
          typeof a.engine !== 'string' || typeof a.first !== 'boolean' || typeof a.aborted !== 'boolean') {
          throw new IllegalAction(this.id, a);
        }
        const last = this.reward(a);
        return { cash: s.cash + last.amount, earned: s.earned + last.amount, paid: s.paid, last, coop: copyCoop(s.coop), race: copyRace(s.race) };
      }
      case 'coop':
        return this.coopReward(s, a);
      case 'race':
        return this.raceReward(s, a);
      case 'tow':
        return this.pay(s, 'tow', this.c.towFee);
      case 'fine':
        if (!isInt(a.amount) || a.amount < 0) throw new IllegalAction(this.id, a);
        return this.pay(s, 'fine', a.amount);
      default:
        throw new IllegalAction(this.id, a);
    }
  }

  private pay(s: EconomyState, op: string, amount: number): EconomyState {
    const fee = Math.min(s.cash, amount);
    return { cash: s.cash - fee, earned: s.earned, paid: s.paid + fee, last: { ...emptyLast(op), amount: fee }, coop: copyCoop(s.coop), race: copyRace(s.race) };
  }

  /** specs/economy.md v5 "apply – coop": capped per person and per UTC day. */
  private coopReward(s: EconomyState, a: { kind: string; peer: unknown; day: unknown; cars?: unknown }): EconomyState {
    const c = this.c;
    if (typeof a.peer !== 'string' || a.peer === '' || !isInt(a.day) || a.day < 0) throw new IllegalAction(this.id, a);
    let base: number;
    switch (a.kind) {
      case 'highfive':
        base = c.coopHighFive;
        break;
      case 'convoy':
        base = c.coopConvoy;
        break;
      case 'duo':
        base = c.coopDuo;
        break;
      case 'thanks':
        base = c.coopThanks ?? 0;
        break;
      case 'win':
        base = c.coopWin ?? 0;
        break;
      case 'team':
        base = c.coopTeam ?? 0;
        break;
      case 'arrive':
        base = c.coopArrive ?? 0;
        break;
      case 'meet':
        if (!isInt(a.cars) || a.cars < 1) throw new IllegalAction(this.id, a);
        base = Math.min(c.coopMeetCap ?? 0, (c.coopMeetPerCar ?? 0) * (a.cars - 1));
        break;
      default:
        throw new IllegalAction(this.id, a);
    }
    const coop = a.day === s.coop.day ? copyCoop(s.coop) : { day: a.day, total: 0, pairs: {}, duo: false };
    if (a.kind === 'duo') {
      if (coop.duo) base = 0;
      else coop.duo = true;
    }
    const had = Object.prototype.hasOwnProperty.call(coop.pairs, a.peer) ? coop.pairs[a.peer]! : 0;
    const amount = Math.max(0, Math.min(base, c.coopPairCap - had, c.coopDayCap - coop.total));
    if (amount > 0) {
      coop.pairs[a.peer] = had + amount;
      coop.total += amount;
    }
    return {
      cash: s.cash + amount, earned: s.earned + amount, paid: s.paid,
      last: { op: 'coop', amount, base, trip: 0, band: 0, first: 0 }, coop, race: copyRace(s.race),
    };
  }

  /** specs/economy.md v6 "apply – race": place, solo, first win of the day, takedowns, day cap. */
  private raceReward(s: EconomyState, a: { place: unknown; finished: unknown; solo: unknown; takedowns: unknown; day: unknown }): EconomyState {
    const c = this.c;
    if (!isInt(a.place) || a.place < 1 || a.place > 8 || typeof a.finished !== 'boolean' || typeof a.solo !== 'boolean' ||
      !isInt(a.takedowns) || a.takedowns < 0 || !isInt(a.day) || a.day < 0) {
      throw new IllegalAction(this.id, a);
    }
    const race = a.day === s.race.day ? copyRace(s.race) : { day: a.day, total: 0, won: false };
    let base = a.finished ? idiv((c.raceBase ?? 0) * (c.racePlacePct?.[a.place - 1] ?? 0), 100) : 0;
    if (a.solo) base = idiv(base * (c.raceSoloPct ?? 0), 100);
    const win = a.finished && a.place === 1;
    const first = win && !race.won ? (c.raceFirstWin ?? 0) : 0;
    if (win) race.won = true;
    const td = a.takedowns * (c.raceTakedown ?? 0);
    const amount = Math.max(0, Math.min(base + first + td, (c.raceDayCap ?? 0) - race.total));
    race.total += amount;
    return {
      cash: s.cash + amount, earned: s.earned + amount, paid: s.paid,
      last: { op: 'race', amount, base, trip: 0, band: td, first }, coop: copyCoop(s.coop), race,
    };
  }

  aiAction(): EconomyAction {
    throw new Error('economy: no opponent');
  }

  result(_s: EconomyState): RulesResult | null {
    return null;
  }
}
