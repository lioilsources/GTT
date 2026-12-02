import 'dart:async';
import 'dart:math' as math;

import 'package:coop_core/coop_core.dart';
import 'package:flutter/foundation.dart';
import 'package:game_loop/game_loop.dart' show LoopOutcome, loopDifficulty;
import 'package:mg_api/mg_api.dart' show TableOutcome;
import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

import '../loop/loop_controller.dart';
import '../sprint/sprint_controller.dart';
import 'coop_controller.dart';
import 'coop_social.dart';
import 'table_link.dart';

enum DuoPhase { none, going, waiting, starting, playing, done }

/// Games together in client F (specs/coop.md v6 "Společné minihry", M8-S4): the match after an
/// accepted invitation, waiting at the spot, the common start, the bar with the other's progress,
/// the verdict and rewards (economy v4), the seat at one table ([TableLink]) and the convoy to a
/// district. Port of web/src/coop/duoUi.ts.
class CoopDuo extends CoopModule implements TableIo {
  CoopDuo(this.coop, this.social, this.loop) {
    client.listeners.add(_event);
    social.onAccept.add(_accepted);
    social.onOutcome.add(_outcome);
    loop
      ..gate = _gate
      ..seedFor = ((spotId) => _launching && _ours(spotId) ? match!.seed : coop.challengeSeed?.call(spotId))
      ..levelFor = ((spotId) => _launching && _ours(spotId) ? match!.level : null)
      ..tableFor = ((spotId) => _launching && link != null && _ours(spotId) ? link : null);
  }

  final CoopController coop;
  final CoopSocial social;
  final LoopController loop;
  CoopClient get client => coop.client!;
  TuningCoop get ct => coop.ct;
  String t(MessageKey k, [Map<String, Object> a = const {}]) => coop.t(k, a);

  pb.Match? match;
  DuoPhase phase = DuoPhase.none;
  TableLink? link;

  /// The strip over the game (waiting, start, the other's progress, the verdict); null = hidden.
  final bar = ValueNotifier<({String text, bool canLeave})?>(null);

  /// The last verdict (tests, debug).
  ({String text, String kind})? verdict;
  bool _launching = false;
  double _launchAt = -1;
  double _startedAt = 0;
  double _lastProgress = double.negativeInfinity;
  DuoScore? _own, _peerDone;
  String _peerLine = '';
  bool _readySent = false;
  double _now = 0;
  double _moveDeadline = -1;
  pb.Match? _lastMatch;
  int _decidedFor = -1;
  Timer? _hide;
  ({Pt centre, String district, List<int> peer, double until})? _convoy;

  List<dynamic> get _spots => coop.game.city.spots.items;
  dynamic _spotOf(pb.Match m) => m.spot < _spots.length ? _spots[m.spot] : null;
  String _spotName(pb.Match m) => (_spotOf(m)?.name as String?) ?? '';
  String _gameOf(pb.Match m) => m.game < MinigameId.values.length ? MinigameId.values[m.game].id : '';
  String _peerName(pb.Match m) => coop.nameOf(Name(m.peerName.adj, m.peerName.noun, m.peerName.num == 0 ? 1 : m.peerName.num));
  bool _ours(String spotId) => match != null && _spotOf(match!)?.id == spotId;
  double _localOf(int serverMs) => coop.nowMs + (serverMs - client.serverNowMs());
  String _mg(String id) {
    final k = messageKey('mg_$id');
    return k == null ? id : t(k);
  }

  void _showBar(String text, bool canLeave) {
    _hide?.cancel();
    bar.value = (text: text, canLeave: canLeave);
  }

  void _reset({bool keepBar = false}) {
    match = null;
    phase = DuoPhase.none;
    link?.close();
    link = null;
    _launchAt = -1;
    _own = _peerDone = null;
    _peerLine = '';
    _readySent = false;
    if (!keepBar) bar.value = null;
  }

  /// "Odejít" on the strip.
  void leave() {
    final m = match;
    if (m == null) return;
    client.matchLeave(m.match);
    coop.showToast(t(MessageKey.coopMatchCancelled));
    _reset();
  }

  // ---------- an accepted invitation opens the match (the inviter) or a convoy goal (both)
  void _accepted(Accepted a) {
    final city = coop.game.city;
    if (a.kind == pb.SignalKind.SIGNAL_INVITE_CONVOY && a.thing.kind == pb.ThingKind.THING_DISTRICT) {
      if (a.thing.index < city.districts.length) {
        final d = city.districts[a.thing.index];
        _convoy = (
          centre: social.districtCentres[a.thing.index],
          district: d.name,
          peer: a.peer.id,
          until: _now + ct.convoyGoalS * 1000,
        );
        coop.showToast(t(MessageKey.coopConvoyGoal, {'district': d.name, 'name': coop.nameOf(a.peer.name)}));
      }
      return;
    }
    if (!a.inviter || a.kind != pb.SignalKind.SIGNAL_INVITE_GAME || a.thing.kind != pb.ThingKind.THING_SPOT) return;
    if (a.thing.index >= city.spots.items.length) return;
    final spot = city.spots.items[a.thing.index];
    if (spot.minigame.isEmpty) return;
    final level = loopDifficulty(null, loop.book.plays[spot.id] ?? 0, coop.tuning.feed);
    client.matchNew(a.peer.slot, a.mode, a.thing.index, level);
  }

  // ---------- loop hooks
  bool _gate(String spotId) {
    final m = match;
    if (m == null || !_ours(spotId) || _launching) return false;
    if (phase == DuoPhase.playing || phase == DuoPhase.done) return false;
    if (m.startMs.toInt() > 0) {
      _launch();
      return true;
    }
    if (!_readySent) _readySent = client.matchReady(m.match, link?.initialFp() ?? 0);
    phase = DuoPhase.waiting;
    _showBar(t(MessageKey.coopMatchWaitPeer, {'name': _peerName(m)}), true);
    return true;
  }

  void _launch() {
    final m = match;
    if (m == null) return;
    final spot = _spotOf(m);
    if (spot == null) return;
    // Sprint: the countdown ends at the common start (specs/coop.md v6 "Krok 3").
    final sprint = loop.worldGames[MinigameId.sprint];
    if (sprint is SprintController && _launchAt > coop.nowMs) {
      sprint.goAtWallMs = DateTime.now().millisecondsSinceEpoch + (_launchAt - coop.nowMs).round();
    }
    _launching = true;
    phase = DuoPhase.playing;
    _startedAt = _now;
    _lastProgress = double.negativeInfinity;
    try {
      loop.start(spot.id as String);
    } finally {
      _launching = false;
    }
    if (loop.request.value == null && !loop.inWorldGame) {
      phase = DuoPhase.starting; // the loop could not start: again on the next frame
      return;
    }
    _refreshBar();
  }

  // ---------- server messages
  void _onMatch() {
    final m = client.match;
    if (m == null) return;
    final again = match?.match == m.match;
    final game = _gameOf(m);
    if (!again) {
      _reset();
      verdict = null;
      match = m;
      phase = DuoPhase.going;
      social.playedWith(hex(m.peer));
      if (m.mode == pb.MatchMode.MATCH_TABLE && isTableGame(game, coop.tuning)) {
        link = TableLink(game, m.seat == 2 ? 2 : 1, _peerName(m), m.seed, coop.tuning, this, unflatten(m.moves));
      }
      if (m.startMs.toInt() == 0) {
        final open = t(MessageKey.coopMatchOpen, {
          'game': _mg(game),
          'mode': t(social.modeKey(m.mode)),
          'name': _peerName(m),
          'place': _spotName(m),
        });
        coop.showToast(open);
        _showBar(
          m.peerReady ? t(MessageKey.coopMatchWaitsForYou, {'name': _peerName(m), 'place': _spotName(m)}) : open,
          true,
        );
      } else if (link != null) {
        _moveDeadline = coop.nowMs + ct.tableMoveS * 1000;
        _launch();
      } else {
        client.matchDone(m.match, stars: 0, score: 0, ms: 0, aborted: true);
        phase = DuoPhase.done;
      }
      return;
    }
    match = m;
    link?.resync(unflatten(m.moves));
    if (m.startMs.toInt() > 0 && link != null && phase != DuoPhase.playing) _launch();
  }

  void _onPeer(pb.MatchPeer p) {
    final m = match;
    if (m == null) return;
    final name = _peerName(m);
    switch (p.state) {
      case pb.PeerState.PEER_READY:
        if (phase == DuoPhase.going) {
          _showBar(t(MessageKey.coopMatchWaitsForYou, {'name': name, 'place': _spotName(m)}), true);
        }
      case pb.PeerState.PEER_PROGRESS:
        if (link != null) {
          link!.confirmed(p.step);
          return;
        }
        _peerLine = _gameOf(m) == 'sprint'
            ? t(MessageKey.coopMatchPeerStep, {'name': name, 'step': p.step})
            : t(MessageKey.coopMatchPeerPlaying, {'name': name, 'seconds': p.step});
      case pb.PeerState.PEER_DONE:
        _peerDone = DuoScore(stars: p.stars, score: p.score, ms: p.ms, aborted: p.aborted);
        _peerLine = p.aborted
            ? t(MessageKey.coopMatchPeerGaveUp, {'name': name})
            : t(MessageKey.coopMatchPeerDone, {'name': name, 'stars': p.stars, 'score': p.score});
        if (_own != null) _decide();
      case pb.PeerState.PEER_AWAY:
        _peerLine = t(MessageKey.coopMatchPeerAway, {'name': name});
        coop.showToast(_peerLine);
      case pb.PeerState.PEER_BACK:
        _peerLine = t(MessageKey.coopMatchPeerBack, {'name': name});
        coop.showToast(_peerLine);
        if (link != null) _moveDeadline = coop.nowMs + ct.tableMoveS * 1000;
      default:
        break;
    }
    _refreshBar();
  }

  void _refreshBar() {
    final m = match;
    if (m == null || phase != DuoPhase.playing) return;
    if (link == null) {
      _showBar(_peerLine.isNotEmpty ? _peerLine : t(MessageKey.coopMatchPeerPlaying, {'name': _peerName(m), 'seconds': 0}), false);
    } else {
      _showBar(_peerLine.isNotEmpty ? _peerLine : t(MessageKey.coopTableYou, {'name': _peerName(m)}), false);
    }
  }

  void _onGo() {
    final m = match;
    if (m == null) return;
    _launchAt = _localOf(m.startMs.toInt());
    if (link != null) _moveDeadline = _launchAt + ct.tableMoveS * 1000;
    phase = DuoPhase.starting;
    if (_gameOf(m) == 'sprint') _launch();
  }

  @override
  String note(String end, TableOutcome outcome) {
    final m = match;
    switch (end) {
      case 'mismatch':
        return t(MessageKey.coopTableVoid);
      case 'timeout':
        return t(MessageKey.coopTableTimeout);
      case 'forfeit':
        return outcome == TableOutcome.win ? t(MessageKey.coopTableForfeit) : t(MessageKey.coopTableTimeout);
      case 'left':
        if (outcome == TableOutcome.lose) return t(MessageKey.coopTableGaveUp);
        if (outcome == TableOutcome.win && m != null) return t(MessageKey.coopMatchLeft, {'name': _peerName(m)});
        return t(MessageKey.coopMatchCancelled);
      case 'expired':
      case 'replaced':
        return t(MessageKey.coopMatchExpired);
      default:
        return m == null ? '' : t(MessageKey.coopTableYou, {'name': _peerName(m)});
    }
  }

  // TableIo
  @override
  void move(int ply, List<int> a, int fp, int next) {
    final m = match;
    if (m != null) client.move(m.match, ply, a, fp, next);
  }

  @override
  void ack(int ply, int fp, int next) {
    final m = match;
    if (m != null) client.moveAck(m.match, ply, fp, next);
  }

  @override
  void leaveMatch() {
    final m = match;
    if (m != null) client.matchLeave(m.match);
  }

  @override
  double? moveLeftS() => _moveDeadline < 0 ? null : (_moveDeadline - coop.nowMs) / 1000;

  void _onEnd(pb.EndReason reason, int loser, int id) {
    final m = match;
    if (m == null || m.match != id) return;
    final l = link;
    if (l != null) {
      final end = l.end(reason, loser);
      if (phase != DuoPhase.playing) {
        if (phase != DuoPhase.done && end.outcome != TableOutcome.voided) coop.showToast(end.note);
        _reset();
      }
      return;
    }
    if (phase == DuoPhase.playing || phase == DuoPhase.done) {
      if (_own != null && reason != pb.EndReason.END_REPLACED) {
        _decide();
      } else if (reason != pb.EndReason.END_DONE) {
        coop.showToast(
          reason == pb.EndReason.END_LEFT
              ? t(MessageKey.coopMatchLeft, {'name': _peerName(m)})
              : t(MessageKey.coopMatchExpired),
        );
      }
      if (phase == DuoPhase.done) {
        _reset(keepBar: true);
      } else {
        match = null;
      }
      return;
    }
    coop.showToast(
      reason == pb.EndReason.END_LEFT
          ? t(MessageKey.coopMatchLeft, {'name': _peerName(m)})
          : (reason == pb.EndReason.END_EXPIRED ? t(MessageKey.coopMatchExpired) : t(MessageKey.coopMatchCancelled)),
    );
    _reset();
  }

  void _event(CoopEvent e) {
    switch (e) {
      case CoopEvent.match:
        _onMatch();
      case CoopEvent.matchPeer:
        final l = [...client.matchPeers];
        client.matchPeers.clear();
        for (final p in l) {
          _onPeer(p);
        }
      case CoopEvent.matchGo:
        _onGo();
      case CoopEvent.moveIn:
        final l = [...client.moveIns];
        client.moveIns.clear();
        for (final x in l) {
          if (link != null && match?.match == x.match) {
            _moveDeadline = coop.nowMs + ct.tableMoveS * 1000;
            link!.incoming(x.ply, x.a);
          }
        }
      case CoopEvent.matchEnd:
        final l = [...client.matchEnds];
        client.matchEnds.clear();
        for (final x in l) {
          _onEnd(x.reason, x.loser, x.match);
        }
      case CoopEvent.matchLost:
        if (link != null && match != null) {
          link!.end(pb.EndReason.END_MISMATCH, 0);
          if (phase != DuoPhase.playing) _reset();
        } else if (match != null) {
          coop.showToast(t(MessageKey.coopMatchCancelled));
          if (phase != DuoPhase.playing) {
            _reset();
          } else {
            match = null;
          }
        }
      default:
        break;
    }
  }

  // ---------- the result of the own game
  void _decide() {
    final m = match ?? _lastMatch;
    final own = _own;
    if (m == null || own == null || _decidedFor == m.match) return;
    _decidedFor = m.match;
    final other = _peerDone ?? const DuoScore(stars: 0, score: 0, ms: 0, aborted: true);
    final id = hex(m.peer), name = _peerName(m);
    social.pay('duo', id);
    String text;
    String kind;
    if (m.mode == pb.MatchMode.MATCH_TEAM) {
      final r = team(own, other, ct.duoTeamGoalStars);
      final amount = r.bonus ? social.pay('team', id) : 0;
      text = r.bonus
          ? t(MessageKey.coopDuoTeamBonus, {'stars': r.stars, 'amount': amount})
          : t(MessageKey.coopDuoTeam, {'stars': r.stars, 'goal': ct.duoTeamGoalStars});
      kind = r.bonus ? 'team-bonus' : 'team';
    } else {
      final w = versus(own, other);
      if (w == 'a') {
        text = t(MessageKey.coopDuoWin, {'name': name, 'amount': social.pay('win', id)});
        kind = 'win';
      } else if (w == 'b') {
        text = t(MessageKey.coopDuoLose, {'name': name});
        kind = 'lose';
      } else {
        text = t(MessageKey.coopDuoDraw, {'name': name});
        kind = 'draw';
      }
    }
    verdict = (text: text, kind: kind);
    coop.showToast(text);
    _showBar(text, false);
    _hideLater(m.match);
  }

  void _hideLater(int id) {
    _hide?.cancel();
    _hide = Timer(Duration(milliseconds: (ct.inviteShowS * 1000).round()), () {
      if (match == null || match!.match == id) bar.value = null;
    });
  }

  void _outcome(LoopOutcome o) {
    final m = match;
    if (m == null || phase != DuoPhase.playing || o.spot != _spotOf(m)?.id) return;
    _lastMatch = m;
    phase = DuoPhase.done;
    final l = link;
    if (l != null) {
      final end = l.finalEnd;
      final id = hex(m.peer);
      if (end != null && end.outcome != TableOutcome.voided) {
        social.pay('duo', id);
        final amount = end.outcome == TableOutcome.win ? social.pay('win', id) : 0;
        final name = _peerName(m);
        final text = switch (end.outcome) {
          TableOutcome.win => t(MessageKey.coopDuoWin, {'name': name, 'amount': amount}),
          TableOutcome.lose => t(MessageKey.coopDuoLose, {'name': name}),
          _ => t(MessageKey.coopDuoDraw, {'name': name}),
        };
        verdict = (text: text, kind: end.outcome.id);
        coop.showToast(text);
      } else if (end != null) {
        verdict = (text: end.note, kind: 'void');
      }
      final mid = m.match;
      _reset(keepBar: true);
      if (verdict != null) _showBar(verdict!.text, false);
      _hideLater(mid);
      if (client.match?.match == mid) client.match = null;
      return;
    }
    _own = DuoScore(
      stars: o.aborted ? 0 : o.stars,
      score: o.aborted ? 0 : o.score,
      ms: loop.lastPlayedMs,
      aborted: o.aborted,
    );
    client.matchDone(m.match, stars: _own!.stars, score: _own!.score, ms: _own!.ms, aborted: _own!.aborted);
    if (_peerDone != null) {
      _decide();
    } else {
      _showBar(t(MessageKey.coopDuoWaitResult, {'name': _peerName(m)}), false);
    }
  }

  @override
  void update(double nowMs, double dt) {
    _now = nowMs;
    link?.tick(nowMs, ct.tableResendS * 1000);
    final m = match;
    if (m != null) {
      if (phase == DuoPhase.starting && _launchAt >= 0) {
        final left = _launchAt - coop.nowMs;
        if (left <= 0) {
          _launch();
        } else {
          _showBar(t(MessageKey.coopMatchStart, {'seconds': (left / 1000).ceil()}), false);
        }
      }
      if (phase == DuoPhase.playing && link == null && _now - _lastProgress >= ct.matchProgressS * 1000) {
        _lastProgress = _now;
        final sprint = loop.worldGames[MinigameId.sprint];
        final step = _gameOf(m) == 'sprint' && sprint is SprintController
            ? (sprint.race?.state.passed ?? 0)
            : ((_now - _startedAt) / 1000).round();
        client.matchProgress(m.match, step, 0);
      }
      // A table game shows its own clock; keep the strip current.
      if (phase == DuoPhase.playing && link != null && _peerLine.isEmpty) _refreshBar();
    }
    final c = _convoy;
    if (c != null) {
      if (_now > c.until) {
        _convoy = null;
      } else {
        final car = coop.game.drive.car;
        final peer = client.peers.values.where((p) => hex(p.id) == hex(c.peer)).firstOrNull;
        final at = math.sqrt(math.pow(car.x - c.centre.x, 2) + math.pow(car.y - c.centre.y, 2)) <= ct.convoyGoalM;
        final together = peer != null &&
            peer.track.visible &&
            peer.track.layer == car.layer &&
            math.sqrt(math.pow(peer.track.x - car.x, 2) + math.pow(peer.track.y - car.y, 2)) <= ct.convoyM;
        if (at && together) {
          final amount = social.pay('arrive', hex(c.peer));
          coop.showToast(t(MessageKey.coopConvoyArrived, {'district': c.district, 'amount': amount}));
          verdict = (text: 'arrive', kind: 'arrive');
          _convoy = null;
        }
      }
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    bar.dispose();
    loop
      ..gate = null
      ..seedFor = null
      ..levelFor = null
      ..tableFor = null;
  }
}
