import 'dart:async';

import 'package:coop_core/coop_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr/qr.dart';
import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

import '../phone/phone_sheet.dart' show phoneText;
import 'coop_env.dart';
import 'coop_layer.dart';
import 'coop_social.dart';

/// Widgets of Spolu S2 (specs/coop.md v4 "Signály, parta a kontakty v klientovi"): horn button,
/// signal wheel, peer card, cards, tag hit boxes, crew in Settings, Contacts, People, feed card.

Widget _btn(String label, VoidCallback? onTap, {bool primary = false, Key? key}) => Padding(
  padding: const EdgeInsets.all(3),
  child: Material(
    key: key,
    color: Color(primary ? Tokens.colorCoopInvite : Tokens.colorPhoneBar),
    borderRadius: BorderRadius.circular(Tokens.radiusButton),
    child: InkWell(
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(
              onTap == null
                  ? Tokens.colorUiTextFaint
                  : (primary ? Tokens.colorCoopNoteInk : Tokens.colorUiText),
            ),
            fontSize: Tokens.fontHudSmall,
            fontWeight: primary ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    ),
  ),
);

Widget _sheet(BuildContext context, String title, VoidCallback onClose, List<Widget> children) => SafeArea(
  child: Align(
    alignment: Alignment.bottomCenter,
    child: Container(
      constraints: BoxConstraints(maxWidth: 520, maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      margin: const EdgeInsets.all(Tokens.spaceSm),
      padding: const EdgeInsets.all(Tokens.spaceSm),
      decoration: BoxDecoration(
        color: const Color(Tokens.colorCoopWheel),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: Color(Tokens.colorUiText), fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Color(Tokens.colorUiText)),
                onPressed: onClose,
              ),
            ],
          ),
          Flexible(child: SingleChildScrollView(child: Column(children: children))),
        ],
      ),
    ),
  ),
);

Widget _group(String title, List<Widget> buttons) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Text(
        title,
        style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontFaint),
      ),
    ),
    Wrap(children: buttons),
  ],
);

/// Installs the S2 HUD parts, Settings part, the Contacts app hooks and the feed/Trips/Passport hooks.
void installSocialUi(CoopSocial s) {
  coopHudParts.add((context, coop) => _SocialHud(s: s));
  coopSettingsParts.add((context, coop) => _CrewSettings(s: s));
  s.coop.phone.feedTop.add((context) => _feedCard(context, s));
  s.coop.phone.travelNote = (context, c) {
    final coop = s.coop;
    if (!coop.on) return null;
    final n = coop.counts?[c.id];
    final day = coop.cityOfDayId == c;
    final parts = [
      if (n != null) phoneText(context, MessageKey.coopCitiesOnline, {'count': n}),
      if (day) phoneText(context, MessageKey.coopCityOfDay),
      ...[for (final f in travelExtra) ?f(context, c)],
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  };
  s.coop.phone.travelRefresh = () => s.coop.refreshCities();
}

/// More Trips lines (S5 meetups).
final List<String? Function(BuildContext context, CityId c)> travelExtra = [];

class _SocialHud extends StatelessWidget {
  const _SocialHud({required this.s});
  final CoopSocial s;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _TagTaps(s: s),
      // The horn: a short press honks, a long one opens the signal wheel (specs/coop.md v4 "Klakson").
      SafeArea(
        child: Align(
          alignment: const Alignment(0.95, 0.15),
          child: _Horn(s: s),
        ),
      ),
      ValueListenableBuilder<CoopCard?>(
        valueListenable: s.card,
        builder: (context, c, _) => c == null
            ? const SizedBox.shrink()
            : SafeArea(
                child: Align(
                  alignment: const Alignment(0, -0.45),
                  child: Container(
                    key: ValueKey('coop_card_${c.kind}'),
                    constraints: const BoxConstraints(maxWidth: 420),
                    margin: const EdgeInsets.all(Tokens.spaceMd),
                    padding: const EdgeInsets.all(Tokens.spaceSm),
                    decoration: BoxDecoration(
                      color: const Color(Tokens.colorCoopWheel),
                      borderRadius: BorderRadius.circular(Tokens.radiusButton),
                      border: Border.all(color: const Color(Tokens.colorCoopInvite)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          c.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(Tokens.colorUiText), fontWeight: FontWeight.w700),
                        ),
                        if (c.text.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              c.text,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
                            ),
                          ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [for (final a in c.actions) _btn(a.label, a.onTap, primary: a.primary)],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
      ValueListenableBuilder<int?>(
        valueListenable: s.wheel,
        builder: (context, to, _) => to == null ? const SizedBox.shrink() : _Wheel(s: s, to: to),
      ),
      ValueListenableBuilder<int?>(
        valueListenable: s.peerSheet,
        builder: (context, slot, _) => slot == null ? const SizedBox.shrink() : _PeerCard(s: s, slot: slot),
      ),
    ],
  );
}

class _Horn extends StatefulWidget {
  const _Horn({required this.s});
  final CoopSocial s;

  @override
  State<_Horn> createState() => _HornState();
}

class _HornState extends State<_Horn> {
  Timer? _hold;

  void _down() {
    _hold?.cancel();
    _hold = Timer(Duration(milliseconds: widget.s.ct.wheelHoldMs), () {
      _hold = null;
      widget.s.openWheel(0);
    });
  }

  void _up() {
    final h = _hold;
    if (h == null) return;
    h.cancel();
    _hold = null;
    widget.s.honk();
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    key: const ValueKey('coop_horn'),
    onPointerDown: (_) => _down(),
    onPointerUp: (_) => _up(),
    onPointerCancel: (_) {
      _hold?.cancel();
      _hold = null;
    },
    child: Tooltip(
      message: phoneText(context, MessageKey.coopHorn),
      child: Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: Color(Tokens.colorCoopTagBg), shape: BoxShape.circle),
        child: const Text('📯', style: TextStyle(fontSize: 24)),
      ),
    ),
  );
}

/// Transparent hit boxes over the name tags of this frame (a tap opens the peer card).
class _TagTaps extends StatefulWidget {
  const _TagTaps({required this.s});
  final CoopSocial s;

  @override
  State<_TagTaps> createState() => _TagTapsState();
}

class _TagTapsState extends State<_TagTaps> {
  late final Timer _t;
  Map<int, Rect> _rects = const {};

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 150), (_) {
      final r = Map<int, Rect>.of(widget.s.coop.tagRects);
      if (r.length != _rects.length || r.entries.any((e) => _rects[e.key] != e.value)) setState(() => _rects = r);
    });
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      for (final e in _rects.entries)
        Positioned.fromRect(
          rect: e.value,
          child: GestureDetector(
            key: ValueKey('coop_tag_${e.key}'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              widget.s.wheel.value = null;
              widget.s.peerSheet.value = e.key;
            },
          ),
        ),
    ],
  );
}

class _Wheel extends StatefulWidget {
  const _Wheel({required this.s, required this.to});
  final CoopSocial s;
  final int to;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  @override
  Widget build(BuildContext context) {
    final s = widget.s, to = widget.to;
    final peer = to != 0 ? s.client.peers[to] : null;
    Widget button(pb.SignalKind k) {
      final inv = isInvite(k);
      final th = s.thingFor(k);
      return _btn(
        s.sigText(k, th),
        inv && th == null ? null : () => s.send(k, to, th),
        key: ValueKey('coop_sig_${k.value}'),
      );
    }

    final gameThing = s.thingFor(pb.SignalKind.SIGNAL_INVITE_GAME);
    return _sheet(
      context,
      peer != null ? s.t(MessageKey.coopWheelTo, {'name': s.coop.nameOf(peer.name)}) : s.t(MessageKey.coopWheelTitle),
      () => s.wheel.value = null,
      [
        _group(s.t(MessageKey.coopWheelStanding), [for (final k in standingSignals) button(k)]),
        _group(s.t(MessageKey.coopWheelMode), [
          for (final m in [pb.MatchMode.MATCH_VERSUS, pb.MatchMode.MATCH_TEAM, pb.MatchMode.MATCH_TABLE])
            _btn(
              s.t(s.modeKey(m)),
              m == pb.MatchMode.MATCH_TABLE && !s.tableAt(gameThing) ? null : () => setState(() => s.inviteMode = m),
              primary: m == s.inviteMode,
              key: ValueKey('coop_mode_${m.value}'),
            ),
        ]),
        _group(s.t(MessageKey.coopWheelInvites), [for (final k in inviteSignals) button(k)]),
        if (s.afterGame) _group(s.t(MessageKey.coopWheelAfter), [for (final k in afterGameSignals) button(k)]),
        if (to == 0)
          for (final f in [...wheelExtra]) f(context, s),
      ],
    );
  }
}

/// More wheel groups to everyone (S3 signs).
final List<Widget Function(BuildContext context, CoopSocial s)> wheelExtra = [];

class _PeerCard extends StatelessWidget {
  const _PeerCard({required this.s, required this.slot});
  final CoopSocial s;
  final int slot;

  @override
  Widget build(BuildContext context) {
    final p = s.client.peers[slot];
    if (p == null) return const SizedBox.shrink();
    final key = p.idHex;
    return _sheet(context, s.coop.nameOf(p.name), () => s.peerSheet.value = null, [
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          _btn(s.t(MessageKey.coopWheelTitle), () => s.openWheel(slot), primary: true),
          if (s.eligible(key) && !s.isContact(key))
            _btn(s.t(MessageKey.coopAddContact), () {
              s.addContact(p.id, p.name);
              s.peerSheet.value = null;
            }),
          _btn(s.t(s.lists.isMuted(key) ? MessageKey.coopUnmute : MessageKey.coopMute), () => s.mute(p)),
          _btn(s.t(MessageKey.coopBlock), () => s.block(p)),
        ],
      ),
    ]);
  }
}

/// Settings → Spolu → crew: new, code, link, QR, copy, leave; the blocked list.
class _CrewSettings extends StatelessWidget {
  const _CrewSettings({required this.s});
  final CoopSocial s;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: s,
    builder: (context, _) {
      final code = s.crew;
      final rows = <Widget>[coopHeading(context, MessageKey.coopParty)];
      if (code != null && code.isNotEmpty) {
        final link = coopPartyLink(partyCode(code));
        rows.addAll([
          coopNote(phoneText(context, MessageKey.coopPartyIn, {'code': partyCode(code)})),
          Center(child: CoopQr(data: link, size: 180)),
          coopNote(link),
          Wrap(
            children: [
              _btn(phoneText(context, MessageKey.coopPartyShare), () async {
                await Clipboard.setData(ClipboardData(text: link));
                s.coop.showToast(phoneText(context.mounted ? context : context, MessageKey.coopPartyCopied));
              }, primary: true),
              _btn(phoneText(context, MessageKey.coopPartyLeave), s.partyLeave),
            ],
          ),
        ]);
      } else {
        rows.add(coopRow(phoneText(context, MessageKey.coopPartyNew), key: const ValueKey('coop_party_new'), onTap: s.partyNew));
      }
      for (final f in [...crewExtra]) {
        final w = f(context, s);
        if (w != null) rows.add(w);
      }
      rows.add(coopNote(phoneText(context, MessageKey.coopPartyHint)));
      if (s.lists.blocked.isNotEmpty) {
        rows.add(coopHeading(context, MessageKey.coopBlockedList));
        for (final b in s.lists.blocked) {
          rows.add(
            Row(
              children: [
                Expanded(child: coopNote(s.coop.nameOf(b.name))),
                _btn(phoneText(context, MessageKey.coopUnblock), () => s.unblock(b)),
              ],
            ),
          );
        }
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
    },
  );
}

/// More crew rows (S5 the crew week).
final List<Widget? Function(BuildContext context, CoopSocial s)> crewExtra = [];

/// A QR code of [data] (the crew link), dark on the sign colour.
class CoopQr extends StatelessWidget {
  const CoopQr({super.key, required this.data, required this.size});
  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    QrImage? img;
    try {
      img = QrImage(QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M));
    } catch (_) {
      img = null;
    }
    if (img == null) return const SizedBox.shrink();
    return CustomPaint(size: Size.square(size), painter: _QrPainter(img));
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.img);
  final QrImage img;

  @override
  void paint(Canvas canvas, Size size) {
    final n = img.moduleCount, q = 2;
    final cell = size.width / (n + 2 * q);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(Tokens.colorCoopNote));
    final ink = Paint()..color = const Color(Tokens.colorCoopNoteInk);
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (img.isDark(r, c)) canvas.drawRect(Rect.fromLTWH((c + q) * cell, (r + q) * cell, cell, cell), ink);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.img != img;
}

/// The feed card "X is driving N m from you" with Jedu (specs/phone.md v6).
Widget? _feedCard(BuildContext context, CoopSocial s) {
  if (!s.coop.on) return null;
  final cards = <Widget>[];
  final n = s.nearest();
  if (n != null) {
    cards.add(
      _feedRow(
        phoneText(context, MessageKey.coopFeedLabel),
        phoneText(context, MessageKey.coopDistance, {'name': s.coop.nameOf(n.p.name), 'meters': (n.d / 10).round() * 10}),
        phoneText(context, MessageKey.coopGo),
        () => s.followPeer(n.p),
        key: const ValueKey('coop_feed_people'),
      ),
    );
  }
  for (final f in [...feedExtra]) {
    final w = f(context, s);
    if (w != null) cards.add(w);
  }
  return cards.isEmpty ? null : Column(mainAxisSize: MainAxisSize.min, children: cards);
}

/// More cards over the feed (S3 challenges).
final List<Widget? Function(BuildContext context, CoopSocial s)> feedExtra = [];

Widget feedRow(String label, String text, String go, VoidCallback onGo, {Key? key, Color? avatar, String? initial}) =>
    _feedRow(label, text, go, onGo, key: key, avatar: avatar, initial: initial);

Widget _feedRow(String label, String text, String go, VoidCallback onGo, {Key? key, Color? avatar, String? initial}) =>
    Container(
      key: key,
      margin: const EdgeInsets.fromLTRB(Tokens.spaceSm, Tokens.spaceXs, Tokens.spaceSm, 0),
      padding: const EdgeInsets.all(Tokens.spaceSm),
      decoration: BoxDecoration(
        color: const Color(Tokens.colorPhoneBar),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: Row(
        children: [
          if (avatar != null)
            Padding(
              padding: const EdgeInsets.only(right: Tokens.spaceSm),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: avatar,
                child: Text(initial ?? '', style: const TextStyle(color: Color(Tokens.colorCoopNoteInk))),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Color(Tokens.colorCoopInvite), fontSize: Tokens.fontFaint)),
                Text(text, style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontHudSmall)),
              ],
            ),
          ),
          _btn(go, onGo, primary: true),
        ],
      ),
    );

/// The Contacts app (specs/phone.md v6): Spolu people on top with state, Jedu za ním and remove.
class CoopContactsScreen extends StatefulWidget {
  const CoopContactsScreen({super.key, required this.s});
  final CoopSocial s;

  @override
  State<CoopContactsScreen> createState() => _CoopContactsScreenState();
}

class _CoopContactsScreenState extends State<CoopContactsScreen> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    final s = widget.s;
    s.client.contactsGet();
    _t = Timer.periodic(Duration(milliseconds: (s.ct.contactsRefreshS * 1000).round()), (_) => s.client.contactsGet());
    s.client.listeners.add(_on);
  }

  void _on(CoopEvent e) {
    if (e == CoopEvent.contacts && mounted) setState(() {});
  }

  @override
  void dispose() {
    _t?.cancel();
    widget.s.client.listeners.remove(_on);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, c = s.client;
    final city = s.coop.game.city;
    final here = CityId.values.indexWhere((x) => x.id == city.id);
    final list = [
      for (final x in c.contacts ?? const <pb.ContactInfo>[])
        if (!s.lists.isBlocked(hex(x.id))) x,
    ];
    return ListView(
      padding: const EdgeInsets.all(Tokens.spaceMd),
      children: [
        coopHeading(context, MessageKey.coopContactsTitle),
        if (c.state != CoopState.joined && c.contacts == null)
          coopNote(phoneText(context, MessageKey.coopOffline))
        else if (list.isEmpty)
          coopNote(phoneText(context, MessageKey.coopContactsNone))
        else
          for (final x in list) _contactRow(context, s, x, here, city.districts.map((d) => d.name).toList()),
      ],
    );
  }

  Widget _contactRow(BuildContext context, CoopSocial s, pb.ContactInfo c, int here, List<String> districts) {
    final name = s.coop.nameOf(Name(c.name.adj, c.name.noun, c.name.num));
    final cityName = c.city < CityId.values.length ? CityId.values[c.city].name : '';
    final district = c.online && c.city == here && c.district > 0 && c.district <= districts.length
        ? districts[c.district - 1]
        : null;
    final status = c.pending
        ? phoneText(context, MessageKey.coopContactPending)
        : !c.online
        ? phoneText(context, MessageKey.coopContactOffline)
        : district != null
        ? phoneText(context, MessageKey.coopContactOnlineIn, {'city': cityName, 'district': district})
        : phoneText(context, MessageKey.coopContactOnline, {'city': cityName});
    return Padding(
      padding: const EdgeInsets.only(bottom: Tokens.spaceSm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(color: Color(Tokens.colorUiText), fontWeight: FontWeight.w700)),
                coopNote(status),
              ],
            ),
          ),
          _btn(
            phoneText(context, MessageKey.coopFollow),
            c.pending || !c.online ? null : () => s.followContact(c),
            primary: true,
          ),
          _btn(phoneText(context, MessageKey.coopContactRemove), () => s.client.contact(c.id, false)),
        ],
      ),
    );
  }
}

/// The People section of the Passport (specs/coop.md v4 "Stránka Lidé").
Widget peopleSection(BuildContext context, CoopSocial s) {
  final ct = s.ct;
  final n = s.lists.people.length;
  final b = badges(n, ct.peopleBadges);
  final got = [for (final k in ct.peopleBadges.take(b.badges)) phoneText(context, MessageKey.coopBadge, {'count': k})];
  final line = [...got, if (b.next > 0) phoneText(context, MessageKey.coopBadgeNext, {'count': b.next})].join(' · ');
  return Column(
    key: const ValueKey('coop_people'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: Tokens.spaceLg),
      Row(
        children: [
          Text(
            phoneText(context, MessageKey.coopPeopleTitle),
            style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          Text(
            phoneText(context, MessageKey.coopPeopleCount, {'count': n}),
            style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: 13),
          ),
        ],
      ),
      if (line.isNotEmpty) coopNote(line),
      const SizedBox(height: Tokens.spaceSm),
      if (n == 0)
        coopNote(phoneText(context, MessageKey.coopPeopleEmpty))
      else
        Wrap(
          spacing: Tokens.spaceSm,
          runSpacing: Tokens.spaceSm,
          children: [
            for (final p in s.lists.people)
              Chip(
                avatar: const Text('★'),
                label: Text(s.coop.nameOf(p.name)),
                backgroundColor: const Color(Tokens.colorPassportStampEmpty),
              ),
          ],
        ),
    ],
  );
}

/// The crew invitation link (specs/coop.md S6, K4): `<base>m/<code>` when the build has a link base
/// with the redirect page, else the web game with `?party=`.
String coopPartyLink(String code, {String host = coopLinkHost}) =>
    host.isNotEmpty ? 'https://$host/m/$code' : '${coopLinkBase()}?party=$code';
