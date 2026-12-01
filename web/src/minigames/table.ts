import type { MinigameEnv, Side, TableEnd } from './api';
import type { RulesResult } from './rules';
import type { ShellApi } from './shell';

/**
 * The other side of a board minigame (specs/minigames/README.md v2): the NPC (solo, the AI answers
 * after `thinkS`, waits while paused) or a person at one table (`env.table`: own moves go to the
 * seat, the other side's moves come from it, the server may end the game). One helper for the six
 * table games so they only check `myTurn()` and call `after()`.
 */
export interface Opponent {
  /** The rules side the local player moves. */
  readonly me: Side;
  readonly table: boolean;
  /** Call after every applied move (own, AI, the other person's); true when the game ended. */
  after(action: Record<string, unknown>): boolean;
  /** The local player may move now. */
  myTurn(): boolean;
  /** The status line: your turn, the opponent's, the other person's (with the move clock). */
  status(): string;
  stop(): void;
}

export interface OpponentOpts {
  api: ShellApi;
  env: MinigameEnv;
  thinkS: number;
  /** Whose turn and whether over, of the current state. */
  state(): { turn: Side; over: boolean };
  /** The whole current state (sent with own moves, fingerprinted). */
  snapshot(): object;
  result(): RulesResult | null;
  /** The AI move of the current state (solo only). */
  aiMove(): Record<string, unknown>;
  /** Applies a move (any side) the way a tap does: apply, redraw, then `after(action)`. Throws when illegal. */
  play(action: Record<string, unknown>): void;
  /** Rebuild from init with these moves and redraw (at one table after a reconnect). */
  reset(history: ReadonlyArray<Record<string, unknown>>): void;
  /** Redraw the status line. */
  refresh(): void;
}

/** A table end as a rules result of the shell (its "player" is always the local player). */
export function endResult(end: TableEnd): RulesResult {
  return { winner: end.outcome === 'win' ? 'player' : end.outcome === 'lose' ? 'ai' : 'draw', stars: end.stars, score: 0 };
}

/** Replays the moves of a table seat from init (contract v2: they carry their own `by`). */
export function withHistory<S>(env: MinigameEnv, s: S, apply: (s: S, a: Record<string, unknown>) => S): S {
  for (const a of env.table?.history ?? []) s = apply(s, a);
  return s;
}

export function opponent(o: OpponentOpts): Opponent {
  const { api, env } = o;
  const t = env.t;
  const table = env.table ?? null;
  const me: Side = table?.side ?? 'player';
  let timer = 0;
  let clock = 0;
  let ended = false;

  const status = (): string => {
    const s = o.state();
    if (s.over || ended) return '';
    if (s.turn !== me) return table ? t('coopTablePeerTurn', { name: table.peer }) : t('opponentTurn');
    const left = table?.moveLeftS() ?? null;
    return left !== null && left <= 30 ? `${t('yourTurn')} · ${t('coopTableMoveTime', { seconds: Math.max(0, Math.ceil(left)) })}` : t('yourTurn');
  };

  const schedule = (): void => {
    window.clearTimeout(timer);
    const s = o.state();
    if (ended || table || s.over || s.turn === me) return;
    timer = window.setTimeout(function tick() {
      if (api.paused) {
        timer = window.setTimeout(tick, 200);
        return;
      }
      if (!ended) o.play(o.aiMove());
    }, o.thinkS * 1000);
  };

  const after = (a: Record<string, unknown>): boolean => {
    const s = o.state();
    if (table) {
      const next = s.over ? null : s.turn;
      if (a['by'] === me) table.played(a, o.snapshot(), next);
      else table.applied(o.snapshot(), next);
    }
    const r = o.result();
    if (r) {
      ended = true;
      window.clearTimeout(timer);
      const end = table ? table.outcome(r.winner) : null;
      timer = window.setTimeout(() => (end ? api.finish(endResult(end), { note: end.note }) : api.finish(r)), 900);
      return true;
    }
    schedule();
    return false;
  };

  if (table) {
    table.onMove = (a) => {
      if (ended) return;
      try {
        o.play(a);
      } catch {
        table.applied(null, null); // the rules refused it: the fingerprints will differ
      }
    };
    table.onReset = (h) => {
      if (!ended) o.reset(h);
    };
    table.onEnd = (end) => {
      if (ended) return;
      ended = true;
      window.clearTimeout(timer);
      o.refresh();
      api.finish(endResult(end), { note: end.note, aborted: end.outcome === 'void' });
    };
    clock = window.setInterval(() => o.refresh(), 500);
  }

  return {
    me,
    table: !!table,
    after,
    myTurn: () => {
      const s = o.state();
      return !ended && !s.over && s.turn === me;
    },
    status,
    stop: () => {
      ended = true;
      window.clearTimeout(timer);
      window.clearInterval(clock);
      table?.close();
    },
  };
}
