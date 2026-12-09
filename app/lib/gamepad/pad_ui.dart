import 'dart:async';

import 'package:drive_core/drive_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_gen/shared_gen.dart';

import '../phone/phone_sheet.dart' show messageKey, phoneText;
import 'gamepad_service.dart';
import 'pad_drive.dart';

/// Rows of the controls table (specs/gamepad.md "Nastavení"): `map.drive` without `none` as
/// (`gamepadBtn_<id>`, `gamepadAct_<action>`), then the left stick → steer, right stick → look.
List<(String, String)> padControlRows(Tuning t) {
  final row = gamepadConfig(t).map['drive']!;
  return [
    for (var i = 0; i < 16; i++)
      if (row[i] != 'none') ('gamepadBtn_${gamepadButtonIds[i]}', 'gamepadAct_${row[i]}'),
    ('gamepadBtn_ls', 'gamepadAct_steer'),
    ('gamepadBtn_rs', 'gamepadAct_look'),
  ];
}

/// The "Ovladač" block of the Settings app (specs/phone.md v9 "Ovladač").
Widget Function(BuildContext) gamepadSettings(Tuning t) =>
    (context) => GamepadSettings(service: gamepad, tuning: t);

class GamepadSettings extends StatelessWidget {
  const GamepadSettings({super.key, required this.service, required this.tuning});
  final GamepadService service;
  final Tuning tuning;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      const small = TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontHudSmall);
      const muted = TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall);
      Widget toggle(String id, MessageKey label, bool on, ValueChanged<bool> set) => Row(
        children: [
          Switch(
            key: ValueKey('gamepad_$id'),
            value: on,
            activeThumbColor: const Color(Tokens.colorRadioAccent),
            onChanged: set,
          ),
          const SizedBox(width: Tokens.spaceSm),
          Expanded(child: Text(phoneText(context, label), style: small)),
        ],
      );
      final r = service.reader;
      return Padding(
        padding: const EdgeInsets.only(top: Tokens.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(phoneText(context, MessageKey.gamepadTitle), style: muted),
            const SizedBox(height: Tokens.spaceXs),
            Text(
              key: const ValueKey('gamepad_status'),
              service.connected && r.name.isNotEmpty ? r.name : phoneText(context, MessageKey.gamepadNone),
              style: small,
            ),
            if (service.phone)
              toggle('rotate', MessageKey.gamepadRotate, service.prefs.rotate, (v) => unawaited(service.setRotate(v))),
            toggle(
              'invertY',
              MessageKey.gamepadInvertY,
              service.prefs.invertY,
              (v) => unawaited(service.setInvertY(v)),
            ),
            const SizedBox(height: Tokens.spaceSm),
            Text(phoneText(context, MessageKey.gamepadControls), style: muted),
            for (final (b, a) in padControlRows(tuning))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      child: Text(
                        phoneText(context, messageKey(b)),
                        style: small.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Expanded(child: Text(phoneText(context, messageKey(a)), style: small)),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// The debug row "Ovladač" (specs/gamepad.md "Ladění"): device, raw keys with values, the
/// per-mille state, mode, active device, module output and the last keyboard key with its device
/// type, so the owner can report what a controller sends without a new build. Refreshed 5× a second.
class PadDebugRow extends StatefulWidget {
  const PadDebugRow({super.key, required this.pad, required this.service});
  final PadDrive pad;
  final GamepadService service;

  @override
  State<PadDebugRow> createState() => _PadDebugRowState();
}

class _PadDebugRowState extends State<PadDebugRow> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  /// The text of the row (public for tests).
  static String text(PadDrive pad, GamepadService service) {
    final r = service.reader, s = pad.state, kb = pad.keyboard;
    String f(double v) => v.toStringAsFixed(2);
    return [
      'device: ${r.connected ? '${r.name} (${r.id})' : '-'}  connected: ${service.connected}  phone: ${service.phone}',
      'raw: ${r.raw.entries.map((e) => '${e.key}=${f(e.value)}').join(', ')}',
      'axes: ${r.axes.join(' ')}',
      'buttons: ${[for (var i = 0; i < 16; i++) '${gamepadButtonIds[i]}:${r.buttons[i]}'].join(' ')}',
      'mode: ${pad.mode}  active: ${pad.active.value.name}  hudHidden: ${pad.hudHidden.value}',
      'out: steer ${s.steer} brake ${s.brake} boost ${s.boost} hand ${s.handbrake} horn ${s.horn} '
          'back ${s.lookBack} l ${s.lx},${s.ly} r ${s.rx},${s.ry} down ${s.down} blocked ${s.blocked}'
          '${s.actions.isEmpty ? '' : ' actions ${s.actions.join(',')}'}',
      'key: ${kb.lastKey.isEmpty ? '-' : '${kb.lastKey} (${kb.lastDevice?.name})'}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) => SelectableText(
    text(widget.pad, widget.service),
    key: const ValueKey('padDebug'),
    style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontFaint, fontFamily: 'monospace'),
  );
}
