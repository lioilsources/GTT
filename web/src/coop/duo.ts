import { EndReason, MatchMode } from '../gen/pb/coop_pb';
import type { Tuning } from '../gen/tuning';
import type { Side, TableEnd, TableSeat } from '../minigames/api';
import { CtyriRules, ctyriConfig } from '../minigames/ctyri/rules';
import { DamaRules, damaConfig } from '../minigames/dama/rules';
import { MlynRules, mlynConfig } from '../minigames/mlyn/rules';
import { PiskvorkyRules, piskvorkyConfig } from '../minigames/piskvorky/rules';
import { ReversiRules, reversiConfig } from '../minigames/reversi/rules';
import { SachyRules, sachyConfig } from '../minigames/sachy/rules';
import { fingerprint, moveAction, moveNumbers, seatSide, tableOutcome, team, versus, type DuoScore, type TableEnd as EndName } from './rules';

/**
 * Games together of client W (specs/coop.md v6 "Společné minihry"), the pure part: the verdict of a
 * same-task match, the reason names, and the link of a seat at one table that keeps the
 * authoritative state (rules, fingerprint after every move, acknowledgements, resync after a
 * reconnect). No DOM; the network goes through the injected `io`.
 */

/** Rules and config of the six table games (coop.table_games) for the link's own state. */
interface TableRules {
  init(config: unknown, seed: number): { turn: Side; over: boolean };
  apply(s: object, a: Record<string, unknown>): { turn: Side; over: boolean };
  result(s: object): { winner: string } | null;
  legalActions(s: object): Array<Record<string, unknown>>;
}

const TABLE: Record<string, (t: Tuning) => { rules: TableRules; config: unknown }> = {
  piskvorky: (t) => ({ rules: new PiskvorkyRules() as unknown as TableRules, config: piskvorkyConfig(t.minigames.piskvorky) }),
  ctyri: (t) => ({ rules: new CtyriRules() as unknown as TableRules, config: ctyriConfig(t.minigames.ctyri) }),
  reversi: (t) => ({ rules: new ReversiRules() as unknown as TableRules, config: reversiConfig(t.minigames.reversi) }),
  dama: (t) => ({ rules: new DamaRules() as unknown as TableRules, config: damaConfig(t.minigames.dama) }),
  mlyn: (t) => ({ rules: new MlynRules() as unknown as TableRules, config: mlynConfig(t.minigames.mlyn) }),
  sachy: (t) => ({ rules: new SachyRules() as unknown as TableRules, config: sachyConfig(t.minigames.sachy) }),
};

export const isTableGame = (game: string, tuning: Tuning): boolean => tuning.coop.tableGames.includes(game) && game in TABLE;

/** MatchEnd.reason as the end name of "Výsledek u stolu". */
export function endName(r: EndReason): EndName {
  switch (r) {
    case EndReason.END_DONE:
      return 'done';
    case EndReason.END_LEFT:
      return 'left';
    case EndReason.END_TIMEOUT:
      return 'timeout';
    case EndReason.END_FORFEIT:
      return 'forfeit';
    case EndReason.END_EXPIRED:
      return 'expired';
    case EndReason.END_REPLACED:
      return 'replaced';
    default:
      return 'mismatch';
  }
}

/** Match.moves (each move as its length then its numbers) as a list of moves. */
export function unflatten(flat: readonly number[]): number[][] {
  const out: number[][] = [];
  for (let i = 0; i < flat.length;) {
    const n = flat[i]!;
    if (n <= 0 || i + 1 + n > flat.length) break;
    out.push(flat.slice(i + 1, i + 1 + n));
    i += 1 + n;
  }
  return out;
}

/** Side → Move.next (1 host, 2 guest, 0 over). */
export const nextSeat = (side: Side | null): number => (side === null ? 0 : side === 'player' ? 1 : 2);

export type Verdict =
  | { kind: 'versus'; outcome: 'win' | 'lose' | 'draw' }
  | { kind: 'team'; stars: number; bonus: boolean };

/** The verdict of a same-task match for the own side (P0 versus / team); a missing peer result = aborted. */
export function duoVerdict(mode: MatchMode, own: DuoScore, peer: DuoScore | null, goal: number): Verdict {
  const other: DuoScore = peer ?? { stars: 0, score: 0, ms: 0, aborted: true };
  if (mode === MatchMode.MATCH_TEAM) return { kind: 'team', ...team(own, other, goal) };
  const w = versus(own, other);
  return { kind: 'versus', outcome: w === 'a' ? 'win' : w === 'b' ? 'lose' : 'draw' };
}

/** What the link sends (the client) and how it tells the time. */
export interface TableIo {
  move(ply: number, a: readonly number[], fp: number, next: number): void;
  ack(ply: number, fp: number, next: number): void;
  leave(): void;
  /** Seconds left on the move clock, or null. */
  moveLeftS(): number | null;
  /** Texts of the end notes. */
  note(end: EndName, outcome: TableEnd['outcome']): string;
}

/**
 * A seat at one table (contract v2). The link keeps the state from `init(config, seed)` and every
 * move (own: `played`, the other's: `incoming`), sends Move / MoveAck with the fingerprint of its
 * state and hands the other side's moves to the game UI (`onMove`). After a reconnect `resync`
 * compares the server's move list with its own: an own move the server missed is sent again, a
 * different history rebuilds the state and the UI (`onReset`).
 */
export class TableLink implements TableSeat {
  readonly side: Side;
  onMove: ((action: Record<string, unknown>) => void) | null = null;
  onReset: ((history: ReadonlyArray<Record<string, unknown>>) => void) | null = null;
  onEnd: ((end: TableEnd) => void) | null = null;
  /** The end of this table for this seat once known (rewards), else null. */
  final: TableEnd | null = null;
  private readonly rules: TableRules;
  private readonly config: unknown;
  private state: { turn: Side; over: boolean };
  private nums: number[][] = [];
  private acts: Array<Record<string, unknown>> = [];
  /** Fingerprint and next seat after each ply (an acknowledgement can be repeated for any ply). */
  private fps: number[] = [];
  private nexts: number[] = [];
  private lastFp = 0;
  private closed = false;
  /** The own last move until the server confirms the other's ack (resent after table_resend_s). */
  private unconfirmed: { ply: number; at: number } | null = null;
  /** Local ms (injected clock). */
  now = 0;

  constructor(
    readonly game: string,
    readonly seat: 1 | 2,
    readonly peer: string,
    readonly seed: number,
    tuning: Tuning,
    private readonly io: TableIo,
    moves: readonly number[][] = [],
  ) {
    const t = TABLE[game];
    if (!t) throw new Error(`not a table game: ${game}`);
    ({ rules: this.rules, config: this.config } = t(tuning));
    this.side = seatSide(seat);
    this.state = this.rules.init(this.config, seed);
    this.rebuild(moves);
  }

  /** Fingerprint of the initial state (MatchReady.fp). */
  initialFp(): number {
    return fingerprint(this.rules.init(this.config, this.seed)).fp;
  }

  get history(): ReadonlyArray<Record<string, unknown>> {
    return this.acts;
  }

  get plies(): number {
    return this.nums.length;
  }

  /** The other seat's side. */
  private get otherSeat(): 1 | 2 {
    return this.seat === 1 ? 2 : 1;
  }

  private rebuild(moves: readonly number[][]): boolean {
    let s = this.rules.init(this.config, this.seed);
    const acts: Array<Record<string, unknown>> = [];
    const fps: number[] = [], nexts: number[] = [];
    for (const [i, a] of moves.entries()) {
      // A move's side is the turn of the state it is played on (both sides alternate, passes too).
      const by = s.turn === 'player' ? 1 : 2;
      const act = moveAction(this.game, a, by);
      if (!act) return false;
      try {
        s = this.rules.apply(s, act);
      } catch {
        return false;
      }
      acts.push(act);
      fps.push(fingerprint(s).fp);
      nexts.push(this.nextFor(s));
      void i;
    }
    this.state = s;
    this.nums = moves.map((m) => [...m]);
    this.acts = acts;
    this.fps = fps;
    this.nexts = nexts;
    this.lastFp = fingerprint(s).fp;
    return true;
  }

  private nextFor(s: { turn: Side; over: boolean }): number {
    return s.over || this.rules.result(s) ? 0 : nextSeat(s.turn);
  }

  private nextOf(): number {
    return this.nextFor(this.state);
  }

  /** Records the state after a new ply (fingerprint and next seat for repeated acks). */
  private record(): void {
    this.lastFp = fingerprint(this.state).fp;
    this.fps.push(this.lastFp);
    this.nexts.push(this.nextOf());
  }

  played(action: Record<string, unknown>): void {
    if (this.closed) return;
    const a = moveNumbers(this.game, action);
    if (!a) return;
    this.state = this.rules.apply(this.state, action);
    this.nums.push(a);
    this.acts.push(action);
    this.record();
    this.io.move(this.nums.length, a, this.lastFp, this.nextOf());
    this.unconfirmed = { ply: this.nums.length, at: this.now };
  }

  /** The server confirmed the other's ack of the own move `ply` (MatchPeer PEER_PROGRESS). */
  confirmed(ply: number): void {
    if (this.unconfirmed && ply >= this.unconfirmed.ply) this.unconfirmed = null;
  }

  /** Every frame: an own move without confirmation goes again after `resendMs` (same ply). */
  tick(nowMs: number, resendMs: number): void {
    this.now = nowMs;
    const u = this.unconfirmed;
    if (!u || this.closed || nowMs - u.at < resendMs) return;
    if (u.ply !== this.nums.length) {
      this.unconfirmed = null;
      return;
    }
    u.at = nowMs;
    this.io.move(u.ply, this.nums[u.ply - 1]!, this.lastFp, this.nextOf());
  }

  /** The UI applied the other side's move (the link acknowledged it already in `incoming`). */
  applied(): void {}

  /** MoveIn: apply, acknowledge with the own fingerprint, then show it. */
  incoming(ply: number, a: readonly number[]): void {
    if (ply >= 1 && ply <= this.nums.length) {
      // already applied (the acknowledgement got lost: an outage or the rate bucket): acknowledge
      // that ply again with the state after it, even when an own move followed meanwhile
      this.io.ack(ply, this.fps[ply - 1] ?? 0, this.nexts[ply - 1] ?? 0);
      return;
    }
    if (ply !== this.nums.length + 1) return;
    this.unconfirmed = null; // the other moved: the own move held
    const act = moveAction(this.game, a, this.otherSeat);
    let ok = false;
    if (act && this.state.turn === seatSide(this.otherSeat)) {
      try {
        this.state = this.rules.apply(this.state, act);
        ok = true;
      } catch {
        ok = false;
      }
    }
    this.nums.push([...a]);
    if (!ok || !act) {
      this.fps.push(0);
      this.nexts.push(0);
      this.io.ack(ply, 0, 0); // the rules refused it: the fingerprints differ, the server voids the game
      return;
    }
    this.acts.push(act);
    this.record();
    this.io.ack(ply, this.lastFp, this.nextOf());
    if (!this.closed) this.onMove?.(act);
  }

  /** Match again after a reconnect: the server's moves against the own ones. */
  resync(server: readonly number[][]): void {
    const same = (x: readonly number[], y: readonly number[]): boolean => x.length === y.length && x.every((v, i) => v === y[i]);
    const prefix = server.length <= this.nums.length && server.every((m, i) => same(m, this.nums[i]!));
    if (prefix && server.length === this.nums.length) return;
    if (prefix && server.length === this.nums.length - 1) {
      // the own last move never reached the server: send it again
      const last = this.acts[this.acts.length - 1]!;
      if (last['by'] === this.side) {
        this.io.move(this.nums.length, this.nums[this.nums.length - 1]!, this.lastFp, this.nextOf());
        return;
      }
    }
    if (this.rebuild(server)) this.onReset?.(this.acts);
  }

  outcome(winner: string): TableEnd {
    const o = tableOutcome(this.seat, 'done', winner, 0);
    return (this.final = { ...o, note: this.io.note('done', o.outcome) });
  }

  /** MatchEnd from the server. END_DONE: the rules result of the own state decides. */
  end(reason: EndReason, loser: number): TableEnd {
    const name = endName(reason);
    const r = this.rules.result(this.state);
    const o = name === 'done' ? tableOutcome(this.seat, 'done', r?.winner ?? 'draw', 0) : tableOutcome(this.seat, name, '', loser);
    const end = { ...o, note: this.io.note(name, o.outcome) };
    if (name !== 'done' || !this.final) this.final = end;
    if (!this.closed && name !== 'done') this.onEnd?.(end);
    return this.final;
  }

  leave(): void {
    if (!this.final) this.final = { outcome: 'lose', stars: 0, note: this.io.note('left', 'lose') };
    this.io.leave();
  }

  moveLeftS(): number | null {
    return this.state.over ? null : this.io.moveLeftS();
  }

  close(): void {
    this.closed = true;
    this.onMove = this.onReset = this.onEnd = null;
  }

  /** Legal moves of the own side now (debug, the smoke test plays with them through the UI). */
  legal(): Array<Record<string, unknown>> {
    if (this.state.over || this.state.turn !== this.side) return [];
    return this.rules.legalActions(this.state).filter((a) => a['by'] !== 'timeout');
  }

  /** Whose turn and whether over (debug, the smoke test). */
  get turn(): { turn: Side; over: boolean } {
    return { turn: this.state.turn, over: this.state.over };
  }

  /** Fingerprint of the own state (tests, the smoke test). */
  get fp(): number {
    return this.lastFp;
  }
}
