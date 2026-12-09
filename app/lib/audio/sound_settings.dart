import 'package:flutter/material.dart';
import 'package:shared_gen/shared_gen.dart';

import '../phone/phone_sheet.dart' show phoneText;
import 'engine_audio.dart';

/// The "Zvuk" block of the Settings app (specs/audio.md "Ve hře"): engine sound and tyres, each
/// a switch and a volume slider; a change applies at once and is stored in `sound.json`.
Widget soundSettings(BuildContext context) => SoundSettings(controller: engineAudio);

class SoundSettings extends StatelessWidget {
  const SoundSettings({super.key, required this.controller});
  final EngineAudioController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final p = controller.prefs;
      Widget row(
        String id,
        MessageKey label,
        bool on,
        ValueChanged<bool> setOn,
        double vol,
        ValueChanged<double> setVol,
      ) => Row(
        children: [
          Switch(
            key: ValueKey('sound_${id}_on'),
            value: on,
            activeThumbColor: const Color(Tokens.colorRadioAccent),
            onChanged: setOn,
          ),
          const SizedBox(width: Tokens.spaceSm),
          SizedBox(
            width: 110,
            child: Text(
              phoneText(context, label),
              style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontHudSmall),
            ),
          ),
          Expanded(
            child: Slider(
              key: ValueKey('sound_${id}_volume'),
              value: vol,
              activeColor: const Color(Tokens.colorRadioAccent),
              onChanged: on ? setVol : null,
            ),
          ),
        ],
      );
      return Padding(
        padding: const EdgeInsets.only(top: Tokens.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              phoneText(context, MessageKey.soundTitle),
              style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall),
            ),
            row(
              'engine',
              MessageKey.soundEngine,
              p.engine,
              controller.setEngine,
              p.engineVolume,
              controller.setEngineVolume,
            ),
            row('tyres', MessageKey.soundTyres, p.tyres, controller.setTyres, p.tyresVolume, controller.setTyresVolume),
          ],
        ),
      );
    },
  );
}
