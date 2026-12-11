import 'package:flutter/material.dart';
import 'package:shared_gen/shared_gen.dart';

import '../l10n/app_localizations.dart';
import '../gamepad/pad_overlay.dart';

/// The first run intro card (specs/firstrun.md "Úvodní karta"): the title, three control lines, the
/// city choice in `CityId` order (the current city highlighted) and "Jedeme". [onClose] gets null to
/// stay (Go or the current city) or the chosen other city; it is called once.
///
/// [extraLines] go under the control lines and [cityNote] under a city name (slots for Spolu,
/// specs/firstrun.md v2/v3); without them the card is v1.
class IntroCard extends StatefulWidget {
  const IntroCard({
    super.key,
    required this.current,
    required this.onClose,
    this.cities = CityId.values,
    this.extraLines = const [],
    this.cityNote,
  });

  final CityId current;
  final List<CityId> cities;
  final void Function(CityId? target) onClose;
  final List<Widget> extraLines;
  final Widget? Function(CityId city)? cityNote;

  @override
  State<IntroCard> createState() => _IntroCardState();
}

class _IntroCardState extends State<IntroCard> {
  bool _closed = false;

  void _close(CityId? target) {
    if (_closed) return;
    _closed = true;
    widget.onClose(target);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const text = TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontHud);
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHud);
    return Positioned.fill(
      // The controller (specs/gamepad.md v2 "Překryvy ovladačem"): "Jedeme" has the focus, B goes.
      child: PadOverlay(
        onClose: () => _close(null),
        child: ColoredBox(
          // The card is modal: taps outside it do not reach the game.
          color: const Color(Tokens.colorUiPill),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Tokens.spaceLg),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Material(
                    key: const ValueKey('intro'),
                    color: const Color(Tokens.colorUiSheet),
                    borderRadius: BorderRadius.circular(Tokens.radiusButton),
                    child: Padding(
                      padding: const EdgeInsets.all(Tokens.spaceLg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l.introTitle,
                            style: const TextStyle(
                              color: Color(Tokens.colorUiText),
                              fontSize: Tokens.fontSpeed,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: Tokens.spaceMd),
                          for (final line in [l.introLine1, l.introLine2, l.introLine3])
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: Tokens.spaceXs),
                              child: Text(line, style: text),
                            ),
                          ...widget.extraLines,
                          const SizedBox(height: Tokens.spaceLg),
                          Text(l.introCity, style: muted.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: Tokens.spaceSm),
                          Wrap(
                            spacing: Tokens.spaceSm,
                            runSpacing: Tokens.spaceSm,
                            children: [
                              for (final c in widget.cities)
                                _CityButton(
                                  city: c,
                                  current: c == widget.current,
                                  note: widget.cityNote?.call(c),
                                  onTap: () => _close(c == widget.current ? null : c),
                                ),
                            ],
                          ),
                          const SizedBox(height: Tokens.spaceLg),
                          PadPrimary(
                            child: Material(
                              color: const Color(Tokens.colorUiRoute),
                              borderRadius: BorderRadius.circular(Tokens.radiusPill),
                              child: InkWell(
                                key: const ValueKey('introGo'),
                                borderRadius: BorderRadius.circular(Tokens.radiusPill),
                                onTap: () => _close(null),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(minHeight: 44),
                                  child: Center(
                                    child: Text(
                                      l.introGo,
                                      style: const TextStyle(
                                        color: Color(Tokens.colorUiBackground),
                                        fontSize: Tokens.fontHud,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CityButton extends StatelessWidget {
  const _CityButton({required this.city, required this.current, required this.onTap, this.note});
  final CityId city;
  final bool current;
  final Widget? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Tokens.radiusPill),
      side: current ? const BorderSide(color: Color(Tokens.colorUiRoute), width: 2) : BorderSide.none,
    );
    return Material(
      key: ValueKey('introCity:${city.id}'),
      color: const Color(Tokens.colorUiPill),
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceMd, vertical: Tokens.spaceXs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  city.name,
                  style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontHud),
                ),
                ?note,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
