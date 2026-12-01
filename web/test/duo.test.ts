import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';

import { duoVerdict, endName, nextSeat, TableLink, unflatten, type TableIo } from '../src/coop/duo';
import { fingerprint, moveAction, moveNumbers, seatSide, tableOutcome } from '../src/coop/rules';
import { EndReason, MatchMode } from '../src/gen/pb/coop_pb';
import { Tuning } from '../src/gen/tuning';
import { rulesModules } from '../src/rules/vectors';
import { Prng } from '../src/rules/prng';

const root = join(__dirname, '..', '..');
const tuning = Tuning.fromJson(parse(readFileSync(join(root, 'content', 'tuning.yaml'), 'utf8')));
const GAMES = ['piskvorky', 'ctyri', 'reversi', 'dama', 'mlyn', 'sachy'] as const;

/** A fake server between two links: Move → MoveIn, MoveAck compared with the mover's fingerprint. */
class Table {
  links: TableLink[] = [];
  moves: number[][] = [];
  pending: { by: number; fp: number; next: number } | null = null;
  ended: string | null = null;
  /** Messages not delivered to a seat while it is "away". */
  away = new Set<number>();
  lost: Array<() => void> = [];
  log: string[] = [];

  io(seat: 1 | 2): TableIo {
    return {
      move: (ply, a, fp, next) => {
        this.log.push(`move ${seat} ${ply}`);
        if (this.away.has(seat)) return; // the socket is down: the move is lost
        if (this.pending || ply !== this.moves.length + 1) return;
        this.moves.push([...a]);
        this.pending = { by: seat, fp, next };
        const other = seat === 1 ? 2 : 1;
        const deliver = (): void => this.links[other - 1]!.incoming(ply, a);
        if (this.away.has(other)) this.lost.push(deliver);
        else deliver();
      },
      ack: (ply, fp, next) => {
        if (this.away.has(seat) || !this.pending || ply !== this.moves.length || this.pending.by === seat) return;
        if (fp !== this.pending.fp || next !== this.pending.next) this.ended = 'mismatch';
        else if (next === 0) this.ended = 'done';
        this.pending = null;
      },
      leave: () => (this.ended = `left ${seat}`),
      moveLeftS: () => null,
      note: (end) => end,
    };
  }
}

function pair(game: string, seed: number, t: Table): [TableLink, TableLink] {
  const a = new TableLink(game, 1, 'B', seed, tuning, t.io(1));
  const b = new TableLink(game, 2, 'A', seed, tuning, t.io(2));
  t.links = [a, b];
  return [a, b];
}

/** Random legal moves from the side to move, played through the links (the UI's played()). */
function playRandom(game: string, t: Table, [a, b]: [TableLink, TableLink], plies: number, rnd: Prng): object {
  const rules = rulesModules[game]!() as unknown as { init(c: unknown, s: number): object; legalActions(s: object): Array<Record<string, unknown>>; apply(s: object, x: unknown): { turn: string; over: boolean } };
  // the test's own rules instance, initialised with the link's config and seed (same state)
  let s = rules.init((a as unknown as { config: unknown }).config, a.seed) as { turn: string; over: boolean };
  for (let i = 0; i < plies && !s.over && !t.ended; i++) {
    const legal = rules.legalActions(s).filter((x) => x['by'] !== 'timeout');
    if (!legal.length) break;
    const act = legal[rnd.nextInt(legal.length)]!;
    (act['by'] === 'player' ? a : b).played(act);
    s = rules.apply(s, act);
  }
  return s;
}

describe('table move as numbers (specs/coop.md v6, P0)', () => {
  it('every move of the table vectors goes to numbers and back unchanged', () => {
    for (const g of GAMES) {
      const v = JSON.parse(readFileSync(join(root, 'vectors', `${g}.json`), 'utf8')) as { cases: Array<{ name: string; steps: Array<{ action: Record<string, unknown> }> }> };
      const c = v.cases.find((x) => x.name.startsWith('table:'))!;
      expect(c, g).toBeTruthy();
      for (const { action } of c.steps) {
        const a = moveNumbers(g, action)!;
        expect(a, `${g} ${JSON.stringify(action)}`).not.toBeNull();
        expect(moveAction(g, a, action['by'] === 'player' ? 1 : 2)).toEqual(action);
      }
    }
  });

  it('timeouts and wrong counts are no moves', () => {
    expect(moveNumbers('dama', { by: 'timeout' })).toBeNull();
    expect(moveNumbers('bowling', { by: 'player', cell: 1 })).toBeNull();
    expect(moveAction('mlyn', [1, 2], 1)).toBeNull();
    expect(moveAction('sachy', [1, 2], 3)).toBeNull();
    expect(seatSide(2)).toBe('ai');
    expect(nextSeat(null)).toBe(0);
    expect(unflatten([2, 21, 17, 1, 5, 3, 9])).toEqual([[21, 17], [5]]);
  });

  it('outcome per seat', () => {
    expect(tableOutcome(2, 'done', 'ai', 0)).toEqual({ outcome: 'win', stars: 3 });
    expect(tableOutcome(1, 'forfeit', '', 2)).toEqual({ outcome: 'win', stars: 3 });
    expect(tableOutcome(1, 'mismatch', '', 1)).toEqual({ outcome: 'void', stars: 0 });
    expect(endName(EndReason.END_TIMEOUT)).toBe('timeout');
  });
});

describe('a seat at one table (contract v2)', () => {
  for (const g of GAMES) {
    it(`${g}: two seats keep one state, every ack matches the mover's fingerprint`, () => {
      const t = new Table();
      const links = pair(g, 4000000000 + g.length, t);
      expect(links[0].initialFp()).toBe(links[1].initialFp());
      const end = playRandom(g, t, links, 400, new Prng(77 + g.length));
      expect(t.ended === null || t.ended === 'done').toBe(true);
      expect(links[0].fp).toBe(links[1].fp);
      expect(links[0].fp).toBe(fingerprint(end).fp);
      expect(links[0].history).toEqual(links[1].history);
    });
  }

  it('a move the rules refuse is acknowledged with fingerprint 0: void', () => {
    const t = new Table();
    const [, b] = pair('dama', 9, t);
    t.moves.push([1, 2]);
    t.pending = { by: 1, fp: 123, next: 2 };
    b.incoming(1, [1, 2]);
    expect(t.ended).toBe('mismatch');
  });

  it('away and back: a lost own move is sent again, a missed move comes as MoveIn, the game goes on', () => {
    const t = new Table();
    const [a, b] = pair('ctyri', 5, t);
    a.played({ by: 'player', col: 3 });
    b.played({ by: 'ai', col: 3 });
    // b goes away; a moves meanwhile (the server keeps it for b)
    t.away.add(2);
    a.played({ by: 'player', col: 4 });
    expect(t.moves.length).toBe(3);
    // b comes back: Match with the acked moves, then the waiting move as MoveIn
    t.away.delete(2);
    b.resync(t.moves.slice(0, 2));
    for (const f of t.lost.splice(0)) f();
    expect(b.plies).toBe(3);
    expect(b.fp).toBe(a.fp);
    expect(t.pending).toBeNull();
    // now b's own move gets lost on the way (socket down) …
    t.away.add(2);
    b.played({ by: 'ai', col: 0 });
    t.away.delete(2);
    expect(t.moves.length).toBe(3);
    // … and the resync after the reconnect sends it again
    b.resync(t.moves);
    expect(t.moves.length).toBe(4);
    expect(a.plies).toBe(4);
    expect(a.fp).toBe(b.fp);
  });

  it('an own move lost on the way goes again after table_resend_s, until confirmed', () => {
    const t = new Table();
    const [a, b] = pair('reversi', 8, t);
    a.now = 0;
    t.away.add(1);
    const first = (new ReversiRulesForTest()).first(a);
    a.played(first);
    t.away.delete(1);
    expect(t.moves.length).toBe(0);
    a.tick(1000, 3000);
    expect(t.moves.length).toBe(0);
    a.tick(3000, 3000);
    expect(t.moves.length).toBe(1);
    expect(b.plies).toBe(1);
    expect(b.fp).toBe(a.fp);
    a.confirmed(1);
    const n = t.log.length;
    a.tick(9000, 3000);
    expect(t.log.length).toBe(n);
  });

  it('a lost ack is repeated for its own ply, also after an own move followed', () => {
    const t = new Table();
    const [a, b] = pair('ctyri', 6, t);
    a.played({ by: 'player', col: 2 });
    const fp1 = b.fp;
    b.played({ by: 'ai', col: 2 }); // b moved on; the server still waits for b's ack of ply 1
    const acks: Array<[number, number]> = [];
    const io = (b as unknown as { io: TableIo }).io;
    const orig = io.ack;
    io.ack = (ply, fp, next) => {
      acks.push([ply, fp]);
      orig(ply, fp, next);
    };
    b.incoming(1, [2]); // a resends ply 1, the server forwards it again
    expect(acks).toEqual([[1, fp1]]);
  });

  it('a different history from the server rebuilds the state and the UI', () => {
    const t = new Table();
    const [a] = pair('piskvorky', 3, t);
    a.played({ by: 'player', cell: 112 });
    let reset: number | null = null;
    a.onReset = (h) => (reset = h.length);
    a.resync([[100], [101], [102]]);
    expect(reset).toBe(3);
    expect(a.plies).toBe(3);
  });

  it('server ends: the outcome per seat with its note', () => {
    const t = new Table();
    const [a, b] = pair('sachy', 3, t);
    let shown: string | null = null;
    b.onEnd = (e) => (shown = e.outcome);
    expect(a.end(EndReason.END_FORFEIT, 2)).toMatchObject({ outcome: 'win', stars: 3, note: 'forfeit' });
    b.end(EndReason.END_FORFEIT, 2);
    expect(shown).toBe('lose');
    expect(a.end(EndReason.END_MISMATCH, 0).outcome).toBe('void');
  });
});

describe('same task verdict (P0 versus / team)', () => {
  const sc = (stars: number, score: number, ms: number, aborted = false): { stars: number; score: number; ms: number; aborted: boolean } => ({ stars, score, ms, aborted });
  it('head to head and team; a missing result counts as aborted', () => {
    expect(duoVerdict(MatchMode.MATCH_VERSUS, sc(2, 100, 5000), sc(2, 100, 6000), 4)).toEqual({ kind: 'versus', outcome: 'win' });
    expect(duoVerdict(MatchMode.MATCH_VERSUS, sc(1, 100, 5000), sc(2, 0, 6000), 4)).toEqual({ kind: 'versus', outcome: 'lose' });
    expect(duoVerdict(MatchMode.MATCH_VERSUS, sc(0, 0, 0, true), null, 4)).toEqual({ kind: 'versus', outcome: 'draw' });
    expect(duoVerdict(MatchMode.MATCH_TEAM, sc(2, 0, 1), sc(2, 0, 1), tuning.coop.duoTeamGoalStars)).toEqual({ kind: 'team', stars: 4, bonus: true });
    expect(duoVerdict(MatchMode.MATCH_TEAM, sc(3, 0, 1), null, 4)).toEqual({ kind: 'team', stars: 3, bonus: false });
  });
});

/** The first legal move of the side to move, from the link's own legal list. */
class ReversiRulesForTest {
  first(l: TableLink): Record<string, unknown> {
    return l.legal()[0]!;
  }
}
