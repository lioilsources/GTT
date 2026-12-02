import 'dart:async';

import 'package:flutter/material.dart';
import 'package:radio_core/radio_core.dart';
import 'package:shared_gen/shared_gen.dart';

import '../phone/phone_sheet.dart' show messageKey, phoneText;
import 'radio_controller.dart';

String stationName(BuildContext context, String id) => phoneText(context, messageKey(stationNameKey(id)));
String stationGenre(BuildContext context, String id) => phoneText(context, messageKey(stationGenreKey(id)));

/// The Radio app of the phone (specs/radio.md "UI"): stations with genre and tempo, the playing one
/// highlighted; a tap tunes and plays; play / stop, volume, the privacy line.
class RadioScreen extends StatelessWidget {
  const RadioScreen({super.key, required this.radio});
  final RadioController radio;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: radio,
    builder: (context, _) {
      final p = radio.prefs;
      return ListView(
        padding: const EdgeInsets.all(Tokens.spaceMd),
        children: [
          for (final s in radio.stations)
            Padding(
              padding: const EdgeInsets.only(bottom: Tokens.spaceXs),
              child: _Row(
                key: ValueKey('radio_${s.id}'),
                name: stationName(context, s.id),
                genre: '${stationGenre(context, s.id)} · ${phoneText(context, MessageKey.radioBpm, {'bpm': s.sound.bpm})}',
                on: p.on && p.station == s.id,
                onTap: () => radio.select(s.id),
              ),
            ),
          const SizedBox(height: Tokens.spaceSm),
          Row(
            children: [
              FilledButton(
                key: const ValueKey('radio_play'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(Tokens.colorRadioAccent),
                  foregroundColor: const Color(Tokens.colorPhoneAppText),
                  minimumSize: const Size(96, 40),
                ),
                onPressed: radio.toggle,
                child: Text(
                  phoneText(context, p.on ? MessageKey.radioStop : MessageKey.radioPlay),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: Tokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      phoneText(context, MessageKey.radioVolume),
                      style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontFaint),
                    ),
                    Slider(
                      key: const ValueKey('radio_volume'),
                      value: p.volume,
                      activeColor: const Color(Tokens.colorRadioAccent),
                      onChanged: radio.setVolume,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Tokens.spaceSm),
          Text(
            phoneText(context, MessageKey.radioPrivacy),
            style: const TextStyle(color: Color(Tokens.colorUiTextFaint), fontSize: Tokens.fontFaint),
          ),
          const SizedBox(height: Tokens.spaceSm),
          Text(
            phoneText(context, MessageKey.radioCredits),
            style: const TextStyle(color: Color(Tokens.colorUiTextFaint), fontSize: Tokens.fontFaint),
          ),
        ],
      );
    },
  );
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.name, required this.genre, required this.on, required this.onTap});
  final String name, genre;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Color(on ? Tokens.colorRadioRowOn : Tokens.colorRadioRow),
    borderRadius: BorderRadius.circular(Tokens.radiusButton),
    child: InkWell(
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
      onTap: onTap,
      child: Container(
        decoration: on
            ? const BoxDecoration(
                border: Border(left: BorderSide(color: Color(Tokens.colorRadioAccent), width: 3)),
              )
            : null,
        padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceMd, vertical: Tokens.spaceSm),
        child: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: TextStyle(
                  color: Color(on ? Tokens.colorRadioAccent : Tokens.colorUiText),
                  fontSize: Tokens.fontHudSmall,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(genre, style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontFaint)),
          ],
        ),
      ),
    ),
  );
}

/// The round HUD button (spec "UI"): a note, accent while playing; a tap cycles the stations.
class RadioButton extends StatelessWidget {
  const RadioButton({super.key, required this.radio});
  final RadioController radio;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: radio,
    builder: (context, _) => Tooltip(
      message: phoneText(context, MessageKey.radioNext),
      child: Material(
        color: const Color(Tokens.colorRadioButton),
        shape: const CircleBorder(),
        child: InkWell(
          key: const ValueKey('btn-radio'),
          customBorder: const CircleBorder(),
          onTap: radio.attached ? radio.cycle : null,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              Icons.music_note,
              size: 20,
              color: Color(radio.prefs.on ? Tokens.colorRadioAccent : Tokens.colorRadioOff),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The toast after a HUD tap: "station · genre" or "radio off", for `radio.toast_s`.
class RadioToast extends StatefulWidget {
  const RadioToast({super.key, required this.radio});
  final RadioController radio;

  @override
  State<RadioToast> createState() => _RadioToastState();
}

class _RadioToastState extends State<RadioToast> {
  late int _seen = widget.radio.toastSerial;
  String? _text;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    widget.radio.addListener(_changed);
  }

  @override
  void dispose() {
    _hide?.cancel();
    widget.radio.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final r = widget.radio;
    if (r.toastSerial == _seen || !mounted) return;
    _seen = r.toastSerial;
    final p = r.prefs;
    _hide?.cancel();
    _hide = Timer(Duration(milliseconds: (r.tuning.toastS * 1000).round()), () {
      if (mounted) setState(() => _text = null);
    });
    setState(() {
      _text = p.on
          ? phoneText(context, MessageKey.radioToast, {
              'station': stationName(context, p.station),
              'genre': stationGenre(context, p.station),
            })
          : phoneText(context, MessageKey.radioOff);
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = _text;
    if (text == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: Center(
        child: Container(
          key: const ValueKey('radio-toast'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(Tokens.colorUiPill),
            borderRadius: BorderRadius.circular(Tokens.radiusPill),
          ),
          child: Text(
            text,
            style: const TextStyle(
              color: Color(Tokens.colorRadioAccent),
              fontSize: Tokens.fontHud,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
