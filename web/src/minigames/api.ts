import type { Locale, MessageKey } from '../gen/i18n';
import type { MinigameContext, MinigameMeta, MinigameResult } from '../gen/schema';
import type { Tuning } from '../gen/tuning';

/** The web side of the minigame contract (specs/minigames/README.md, DUALSTACK 6.5). */
export interface Minigame {
  meta: MinigameMeta;
  /** Mounts the game into `host`; returns unmount. `onFinish` is called once. */
  mount(host: HTMLElement, ctx: MinigameContext, onFinish: (r: MinigameResult) => void): () => void;
}

/** What a game needs from the app besides the contract context. */
export interface MinigameEnv {
  tuning: Tuning;
  locale: Locale;
  t: (k: MessageKey, a?: Record<string, string | number>) => string;
  /** The NPC opponent (MinigameContext.opponentId) resolved by the launcher; its line shows on the result screen. */
  opponent?: MinigameOpponent;
  /** v2: a seat at one table with another person (specs/minigames/README.md "Místo u stolu"), or none. */
  table?: TableSeat;
}

/** The rules side of a seat at one table: the host plays "player", the guest "ai". */
export type Side = 'player' | 'ai';

/** How a table game ended for this seat (specs/coop.md v6 "Výsledek u stolu"). */
export interface TableEnd {
  outcome: 'win' | 'lose' | 'draw' | 'void';
  stars: number;
  /** The line under the result title (forfeit, timeout, void …). */
  note: string;
}

/**
 * A seat at one table (contract v2): the game draws from `side`, takes input only on its turn and
 * plays the other side's moves as they come; the seat carries them over the network.
 */
export interface TableSeat {
  readonly side: Side;
  /** The other person's name (status line). */
  readonly peer: string;
  /** Moves already played (both sides, in order): replayed from init before the first draw. */
  readonly history: ReadonlyArray<Record<string, unknown>>;
  /** After an own move was applied: the move, the new state and whose turn it is (null = over). */
  played(action: Record<string, unknown>, state: object, next: Side | null): void;
  /** After a move of the other side was applied (the acknowledgement with the own fingerprint); null = the rules refused it. */
  applied(state: object | null, next: Side | null): void;
  /** The other side's move: the game applies it (or answers with an illegal one: applied with null). */
  onMove: ((action: Record<string, unknown>) => void) | null;
  /** The whole game again (after a reconnect that missed moves): rebuild from init + history. */
  onReset: ((history: ReadonlyArray<Record<string, unknown>>) => void) | null;
  /** The server ended the game (timeout, forfeit, left, void): show it. */
  onEnd: ((end: TableEnd) => void) | null;
  /** The rules ended the game: this seat's outcome. */
  outcome(winner: string): TableEnd;
  /** Give up (the pause sheet): the other wins. */
  leave(): void;
  /** Seconds left for the move of the side to move, or null (no clock yet). */
  moveLeftS(): number | null;
  /** The game is gone (unmounted). */
  close(): void;
}

/**
 * A minigame played in the running world (engine `drive`, e.g. Taxi, specs/minigames/taxi.md):
 * the loop starts it at its spot instead of mounting a full-screen game; the world keeps running.
 */
export interface WorldMinigame {
  readonly active: boolean;
  /** Starts at the spot; `onFinish` is called once when it ends (the loop shows its result). */
  start(spotId: string, ctx: MinigameContext, onFinish: (r: MinigameResult) => void, opts?: WorldStartOpts): void;
}

/** v2 extras of a world minigame start (Spolu, specs/coop.md v6 "Krok 3"). */
export interface WorldStartOpts {
  /** performance.now() ms when the countdown must end (a common start with another person). */
  goAt?: number;
}

/** An NPC opponent as the shell needs it (specs/dialogue.md "Hláška soupeře"). */
export interface MinigameOpponent {
  id: string;
  name: string;
  /** Index into tokens colorNpcPortraits (placeholder portrait). */
  portrait: number;
  /** The quip for the player's outcome, in the env locale. */
  line(winner: 'player' | 'ai' | 'draw'): string;
}
