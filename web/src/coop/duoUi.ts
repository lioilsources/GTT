import type { DriveWorld } from '../drive/driveWorld';
import type { MessageKey } from '../gen/i18n';
import { minigameIdValues } from '../gen/ids';
import { EndReason, MatchMode, PeerState, SignalKind, ThingKind, type Match, type MatchPeer } from '../gen/pb/coop_pb';
import type { Tuning } from '../gen/tuning';
import { loopDifficulty } from '../loop/logic';
import { h } from '../minigames/dom';
import type { PhoneApi } from '../phone';
import type { CoopClient, Peer } from './client';
import { duoVerdict, endName, isTableGame, TableLink, unflatten, type Verdict } from './duo';
import type { Name } from './identity';
import type { TableEnd } from '../minigames/api';
import type { DuoScore } from './rules';
import { hex, ringCentre } from './social';
import type { SocialApi, SocialLoop } from './socialUi';

/**
 * Games together in client W (specs/coop.md v6 "Společné minihry", M8-S4): the match after an
 * accepted invitation, waiting at the spot, the common start, the bar with the other's progress,
 * the verdict and rewards (economy v4), the seat at one table (TableLink) and the convoy to a
 * district. Off without Spolu.
 */

type T = (k: MessageKey, a?: Record<string, string | number>) => string;

export interface DuoEnv {
  client: CoopClient;
  social: SocialApi;
  tuning: Tuning;
  t: T;
  drive: DriveWorld;
  phone: PhoneApi;
  loop: SocialLoop | null;
  nameOf: (n: Name) => string;
}

export interface DuoApi {
  update(nowMs: number, dt: number): void;
  /** The match of this player (debug, tests), or null. */
  readonly match: Match | null;
  /** The seat at one table (debug, tests), or null. */
  readonly table: TableLink | null;
  /** The last verdict shown (debug, tests). */
  readonly verdict: { text: string; kind: string } | null;
  /** Phase of the match (debug, tests). */
  readonly phase: Phase;
}

type Phase = 'none' | 'going' | 'waiting' | 'starting' | 'playing' | 'done';

export function installDuo(env: DuoEnv): DuoApi {
  const { client, social, tuning, t, drive, phone, loop } = env;
  const ct = tuning.coop;
  const city = drive.city;
  const spots = city.spots.items;
  let now = 0;

  let match: Match | null = null;
  let phase: Phase = 'none';
  let link: TableLink | null = null;
  let launching = false;
  let launchAt = -1; // local ms of the start (full-screen games start then)
  let startedAt = 0;
  let lastProgress = -Infinity;
  let own: DuoScore | null = null;
  let peerDone: DuoScore | null = null;
  let peerLine = '';
  let verdict: { text: string; kind: string } | null = null;
  let readySent = false;

  const spotOf = (m: Match): (typeof spots)[number] | undefined => spots[m.spot];
  const gameOf = (m: Match): string => minigameIdValues[m.game] ?? '';
  const peerName = (m: Match): string => env.nameOf(m.peerName ?? { adj: 0, noun: 0, num: 1 });
  const modeKey = (m: MatchMode): MessageKey => (m === MatchMode.MATCH_TEAM ? 'coopMode_team' : m === MatchMode.MATCH_TABLE ? 'coopMode_table' : 'coopMode_versus');
  const localOf = (serverMs: number): number => performance.now() + (serverMs - client.serverNowMs());

  // ---------- the bar over the game and the waiting card
  const bar = h('div.coop-duo-bar', { hidden: true });
  bar.id = 'coop-duo-bar';
  const barText = h('span.coop-duo-text', {});
  const leaveBtn = h('button.coop-btn.coop-duo-leave', { type: 'button', onclick: () => leave() }, t('coopMatchLeave'));
  bar.append(barText, leaveBtn);
  document.body.append(bar);
  const showBar = (text: string, canLeave: boolean): void => {
    barText.textContent = text;
    leaveBtn.hidden = !canLeave;
    bar.hidden = false;
  };

  const reset = (keepBar = false): void => {
    match = null;
    phase = 'none';
    link?.close();
    link = null;
    launchAt = -1;
    own = peerDone = null;
    peerLine = '';
    readySent = false;
    if (!keepBar) bar.hidden = true;
  };

  const leave = (): void => {
    if (!match) return;
    client.matchLeave(match.match);
    phone.toast(t('coopMatchCancelled'));
    reset();
  };

  // ---------- an accepted invitation opens the match (the inviter) or a convoy goal (both)
  let convoy: { centre: { x: number; y: number }; district: string; peer: Uint8Array; until: number } | null = null;
  social.onAccept.push((a) => {
    if (a.kind === SignalKind.SIGNAL_INVITE_CONVOY && a.thing.kind === ThingKind.THING_DISTRICT) {
      const d = city.districts[a.thing.index];
      if (d) {
        convoy = { centre: ringCentre(d.ring), district: d.name, peer: a.peer.id, until: now + ct.convoyGoalS * 1000 };
        phone.toast(t('coopConvoyGoal', { district: d.name, name: env.nameOf(a.peer.name) }));
      }
      return;
    }
    if (!a.inviter || a.kind !== SignalKind.SIGNAL_INVITE_GAME || a.thing.kind !== ThingKind.THING_SPOT) return;
    const spot = spots[a.thing.index];
    if (!spot?.minigame) return;
    const level = loopDifficulty(null, loop?.book.plays[spot.id] ?? 0, tuning.feed);
    client.matchNew(a.peer.slot, a.mode, a.thing.index, level);
  });

  // ---------- loop hooks
  const ours = (spotId: string): boolean => !!match && spotOf(match)?.id === spotId;
  if (loop) {
    loop.gate = (spotId) => {
      if (!match || !ours(spotId) || launching) return false;
      if (phase === 'playing' || phase === 'done') return false; // a game after the match is solo again
      if (Number(match.startMs) > 0) {
        launch();
        return true;
      }
      if (!readySent) {
        readySent = client.matchReady(match.match, link?.initialFp() ?? 0);
      }
      phase = 'waiting';
      showBar(t('coopMatchWaitPeer', { name: peerName(match) }), true);
      return true;
    };
    const prevSeed = loop.seedFor ?? null;
    loop.seedFor = (spotId) => (launching && match && ours(spotId) ? match.seed : (prevSeed?.(spotId) ?? null));
    loop.levelFor = (spotId) => (launching && match && ours(spotId) ? match.level : null);
    loop.tableFor = (spotId) => (launching && link && ours(spotId) ? link : null);
    loop.worldOpts = (spotId) => (launching && match && ours(spotId) && launchAt > performance.now() ? { goAt: launchAt } : null);
  }

  const launch = (): void => {
    if (!match || !loop?.start) return;
    const spot = spotOf(match);
    if (!spot) return;
    launching = true;
    phase = 'playing';
    startedAt = now;
    lastProgress = -Infinity;
    try {
      loop.start(spot.id);
    } finally {
      launching = false;
    }
    if (!loop.playing) {
      // the loop could not start (busy, another world game): try again on the next frame
      phase = 'starting';
      return;
    }
    refreshBar();
  };

  // ---------- server messages
  const onMatch = (): void => {
    const m = client.match;
    if (!m) return;
    const again = match?.match === m.match;
    const game = gameOf(m);
    if (!again) {
      reset();
      verdict = null;
      match = m;
      phase = 'going';
      social.playedWith(hex(m.peer));
      if (m.mode === MatchMode.MATCH_TABLE && isTableGame(game, tuning)) {
        link = new TableLink(game, m.seat === 2 ? 2 : 1, peerName(m), m.seed, tuning, {
          move: (ply, a, fp, next) => match && client.move(match.match, ply, a, fp, next),
          ack: (ply, fp, next) => match && client.moveAck(match.match, ply, fp, next),
          leave: () => {
            if (match) client.matchLeave(match.match);
          },
          moveLeftS: () => moveDeadline < 0 ? null : (moveDeadline - performance.now()) / 1000,
          note: (end, outcome) => tableNote(end, outcome),
        }, unflatten(m.moves));
      }
      if (Number(m.startMs) === 0) {
        phone.toast(t('coopMatchOpen', { game: t(`mg_${game}` as MessageKey), mode: t(modeKey(m.mode)), name: peerName(m), place: spotOf(m)?.name ?? '' }));
        showBar(m.peerReady ? t('coopMatchWaitsForYou', { name: peerName(m), place: spotOf(m)?.name ?? '' }) : t('coopMatchOpen', {
          game: t(`mg_${game}` as MessageKey), mode: t(modeKey(m.mode)), name: peerName(m), place: spotOf(m)?.name ?? '',
        }), true);
      } else if (link) {
        // a fresh page with a running table (reload): sit down again
        moveDeadline = performance.now() + ct.tableMoveS * 1000;
        launch();
      } else {
        // a same-task game from before a reload is lost: it counts as given up
        client.matchDone(m.match, { stars: 0, score: 0, ms: 0, aborted: true });
        phase = 'done';
      }
      return;
    }
    match = m;
    // the same match again after a reconnect
    if (link) link.resync(unflatten(m.moves));
    if (Number(m.startMs) > 0 && link && phase !== 'playing') launch();
  };

  let moveDeadline = -1;
  const onPeer = (p: MatchPeer): void => {
    if (!match) return;
    const name = peerName(match);
    switch (p.state) {
      case PeerState.PEER_READY:
        if (phase === 'going') showBar(t('coopMatchWaitsForYou', { name, place: spotOf(match)?.name ?? '' }), true);
        break;
      case PeerState.PEER_PROGRESS:
        if (link) {
          link.confirmed(p.step); // at one table: the server confirms the other's ack of the own move
          return;
        }
        peerLine = gameOf(match) === 'sprint' ? t('coopMatchPeerStep', { name, step: p.step }) : t('coopMatchPeerPlaying', { name, seconds: p.step });
        break;
      case PeerState.PEER_DONE:
        peerDone = { stars: p.stars, score: p.score, ms: p.ms, aborted: p.aborted };
        peerLine = p.aborted ? t('coopMatchPeerGaveUp', { name }) : t('coopMatchPeerDone', { name, stars: p.stars, score: p.score });
        if (own) decide();
        break;
      case PeerState.PEER_AWAY:
        peerLine = t('coopMatchPeerAway', { name });
        phone.toast(peerLine);
        break;
      case PeerState.PEER_BACK:
        peerLine = t('coopMatchPeerBack', { name });
        phone.toast(peerLine);
        if (link) moveDeadline = performance.now() + ct.tableMoveS * 1000;
        break;
      default:
        break;
    }
    refreshBar();
  };

  const refreshBar = (): void => {
    if (!match) return;
    if (phase === 'playing' && !link) showBar(peerLine || t('coopMatchPeerPlaying', { name: peerName(match), seconds: 0 }), false);
    else if (phase === 'playing' && link) showBar(peerLine || t('coopTableYou', { name: peerName(match) }), false);
  };

  const onGo = (): void => {
    if (!match) return;
    launchAt = localOf(Number(match.startMs));
    if (link) moveDeadline = launchAt + ct.tableMoveS * 1000;
    phase = 'starting';
    // Sprint: the countdown runs in the world until the common start; other games start then.
    if (gameOf(match) === 'sprint') launch();
  };

  const tableNote = (end: string, outcome: TableEnd['outcome']): string => {
    switch (end) {
      case 'mismatch':
        return t('coopTableVoid');
      case 'timeout':
        return t('coopTableTimeout');
      case 'forfeit':
        return outcome === 'win' ? t('coopTableForfeit') : t('coopTableTimeout');
      case 'left':
        return outcome === 'lose' ? t('coopTableGaveUp') : outcome === 'win' && match ? t('coopMatchLeft', { name: peerName(match) }) : t('coopMatchCancelled');
      case 'expired':
      case 'replaced':
        return t('coopMatchExpired');
      default:
        return match ? t('coopTableYou', { name: peerName(match) }) : '';
    }
  };

  const onEnd = (reason: EndReason, loser: number, id: number): void => {
    if (!match || match.match !== id) return;
    if (link) {
      const end = link.end(reason, loser);
      // the table game shows the end itself (onEnd) while mounted; after it the rewards follow the outcome
      if (phase !== 'playing') {
        if (phase !== 'done' && end.outcome !== 'void') phone.toast(end.note);
        reset();
      }
      return;
    }
    if (phase === 'playing' || phase === 'done') {
      if (own && reason !== EndReason.END_REPLACED) decide();
      else if (reason !== EndReason.END_DONE) phone.toast(reason === EndReason.END_LEFT ? t('coopMatchLeft', { name: peerName(match) }) : t('coopMatchExpired'));
      if (phase === 'done') reset(true);
      else match = null; // the own game goes on solo
      return;
    }
    phone.toast(reason === EndReason.END_LEFT ? t('coopMatchLeft', { name: peerName(match) }) : reason === EndReason.END_EXPIRED ? t('coopMatchExpired') : t('coopMatchCancelled'));
    reset();
  };

  client.listeners.push((e) => {
    switch (e) {
      case 'match':
        onMatch();
        break;
      case 'matchPeer':
        for (const p of client.matchPeers.splice(0)) onPeer(p);
        break;
      case 'matchGo':
        onGo();
        break;
      case 'moveIn':
        for (const m of client.moveIns.splice(0)) {
          if (link && match?.match === m.match) {
            moveDeadline = performance.now() + ct.tableMoveS * 1000;
            link.incoming(m.ply, m.a);
          }
        }
        break;
      case 'matchEnd':
        for (const x of client.matchEnds.splice(0)) onEnd(x.reason, x.loser, x.match);
        break;
      case 'matchLost':
        if (link && match) {
          link.end(EndReason.END_MISMATCH, 0);
          if (phase !== 'playing') reset();
        } else if (match) {
          phone.toast(t('coopMatchCancelled'));
          if (phase !== 'playing') reset();
          else match = null;
        }
        break;
      default:
        break;
    }
  });

  // ---------- the result of the own game
  let decidedFor = -1;
  const decide = (): void => {
    const m = match ?? lastMatch;
    if (!m || !own || decidedFor === m.match) return;
    decidedFor = m.match;
    const v: Verdict = duoVerdict(m.mode, own, peerDone, ct.duoTeamGoalStars);
    const p = { id: m.peer };
    const name = peerName(m);
    social.pay('duo', p);
    let text: string;
    if (v.kind === 'team') {
      const amount = v.bonus ? social.pay('team', p) : 0;
      text = v.bonus ? t('coopDuoTeamBonus', { stars: v.stars, amount }) : t('coopDuoTeam', { stars: v.stars, goal: ct.duoTeamGoalStars });
    } else if (v.outcome === 'win') text = t('coopDuoWin', { name, amount: social.pay('win', p) });
    else if (v.outcome === 'lose') text = t('coopDuoLose', { name });
    else text = t('coopDuoDraw', { name });
    verdict = { text, kind: v.kind === 'team' ? (v.bonus ? 'team-bonus' : 'team') : v.outcome };
    phone.toast(text);
    showBar(text, false);
    window.setTimeout(() => {
      if (!match || match.match === m.match) bar.hidden = true;
    }, ct.inviteShowS * 1000);
  };
  let lastMatch: Match | null = null;

  loop?.onOutcome.push((o) => {
    if (!match || phase !== 'playing' || o.spot !== spotOf(match)?.id) return;
    lastMatch = match;
    phase = 'done';
    if (link) {
      // one table: the outcome is the table's (win 3, draw 1, else 0; void pays nothing)
      const end = link.final;
      const p = { id: match.peer };
      if (end && end.outcome !== 'void') {
        social.pay('duo', p);
        const amount = end.outcome === 'win' ? social.pay('win', p) : 0;
        const name = peerName(match);
        const text = end.outcome === 'win' ? t('coopDuoWin', { name, amount }) : end.outcome === 'lose' ? t('coopDuoLose', { name }) : t('coopDuoDraw', { name });
        verdict = { text, kind: end.outcome };
        phone.toast(text);
      } else if (end) verdict = { text: end.note, kind: 'void' };
      const id = match.match;
      reset(true);
      if (verdict) showBar(verdict.text, false);
      window.setTimeout(() => {
        if (!match) bar.hidden = true;
      }, ct.inviteShowS * 1000);
      if (client.match?.match === id) client.match = null;
      return;
    }
    own = { stars: o.aborted ? 0 : o.stars, score: o.aborted ? 0 : o.score, ms: Math.round(o.playedMs ?? 0), aborted: o.aborted };
    client.matchDone(match.match, own);
    if (peerDone) decide();
    else showBar(t('coopDuoWaitResult', { name: peerName(match) }), false);
  });

  // ---------- per frame
  const update = (nowMs: number): void => {
    now = nowMs;
    link?.tick(nowMs, ct.tableResendS * 1000);
    if (match) {
      if (phase === 'starting' && launchAt >= 0) {
        const left = launchAt - performance.now();
        if (left <= 0) launch();
        else showBar(t('coopMatchStart', { seconds: Math.ceil(left / 1000) }), false);
      }
      if (phase === 'playing' && !link && now - lastProgress >= ct.matchProgressS * 1000) {
        lastProgress = now;
        const sprint = gameOf(match) === 'sprint' ? (loop?.worldGames?.['sprint'] as { race?: { state: { passed: number } } | null } | undefined)?.race : null;
        client.matchProgress(match.match, sprint ? sprint.state.passed : (now - startedAt) / 1000, 0);
      }
    }
    // convoy to a district: both there together pays `arrive` once
    if (convoy) {
      if (now > convoy.until) convoy = null;
      else {
        const c = drive.car;
        const peer = [...client.peers.values()].find((p: Peer) => hex(p.id) === hex(convoy!.peer));
        const at = Math.hypot(c.x - convoy.centre.x, c.y - convoy.centre.y) <= ct.convoyGoalM;
        const together = !!peer && peer.track.visible && peer.track.layer === c.layer &&
          Math.hypot(peer.track.x - c.x, peer.track.y - c.y) <= ct.convoyM;
        if (at && together) {
          const amount = social.pay('arrive', { id: convoy.peer });
          phone.toast(t('coopConvoyArrived', { district: convoy.district, amount }));
          verdict = { text: 'arrive', kind: 'arrive' };
          convoy = null;
        }
      }
    }
  };

  return {
    update,
    get match() {
      return match;
    },
    get table() {
      return link;
    },
    get verdict() {
      return verdict;
    },
    get phase() {
      return phase;
    },
  };
}

export { endName };
