import 'package:flutter/material.dart';
import 'package:mg_api/mg_api.dart';
import 'package:shared_gen/shared_gen.dart';

import '../l10n/app_localizations.dart';
import '../loop/loop_controller.dart';
import 'booths_controller.dart';
import '../gamepad/pad_drive.dart' show CtxKind;
import '../gamepad/pad_overlay.dart';
import '../gamepad/pad_ui.dart' show PadCtxBadge;

/// Booth HUD over the world (specs/booths.md): the "Zvednout" context button (in the place of
/// "Hrát", which yields to it), the ringing toast and the offer card.
class BoothsLayer extends StatelessWidget {
  const BoothsLayer({super.key, required this.booths});
  final BoothsController booths;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final locale = messageLocales.contains(lang) ? lang : 'en';
    return SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([booths, booths.card, booths.answerable, booths.ringingToast]),
        builder: (context, _) {
          final c = booths.card.value;
          return Stack(
            children: [
              if (booths.ringingToast.value)
                Align(
                  alignment: const Alignment(0, -0.55),
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(Tokens.colorUiPill),
                        borderRadius: BorderRadius.circular(Tokens.radiusPill),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceMd, vertical: Tokens.spaceSm),
                        child: Text(
                          l.boothRinging,
                          style: const TextStyle(
                            color: Color(Tokens.colorBoothRing),
                            fontSize: Tokens.fontHudSmall,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (booths.answerable.value && c == null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 148,
                  child: Center(
                    child: PadCtxBadge(
                      kind: CtxKind.boothAnswer,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(Tokens.colorBoothBody),
                          foregroundColor: const Color(Tokens.colorUiText),
                        ),
                        onPressed: () {
                          if (booths.canAnswer()) booths.answer();
                        },
                        child: Text(l.boothAnswer),
                      ),
                    ),
                  ),
                ),
              if (c != null)
                Positioned.fill(
                  // "Nechat být" is the card's close (B, ≡; specs/gamepad.md v2 "Překryvy ovladačem").
                  child: PadOverlay(
                    onClose: booths.skip,
                    child: _OfferCard(booths: booths, card: c, locale: locale),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

const _cardW = 360.0;

/// The offer after "Zvednout": host, minigame, place and bonus; "Jedu" / "Nechat být".
class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.booths, required this.card, required this.locale});
  final BoothsController booths;
  final BoothCard card;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final o = card.offer;
    final mg = booths.gameOf(o);
    final key = mg.isEmpty ? null : LoopController.nameKey(mg);
    final game = key == null ? o.spot : tr(locale, key);
    final id = booths.hostId(card.booth);
    final bust = id == null ? null : artIndex.bust(id);
    return BoothOfferCard(
      title: card.booth.name,
      bust: bust,
      text: l.boothCall(o.bonus, game, booths.hostName(card.booth), booths.phone.spotName(o.spot)),
      goLabel: l.boothGo,
      skipLabel: l.boothSkip,
      onGo: booths.go,
      onSkip: booths.skip,
    );
  }
}

/// The drawn offer card. On a short screen (landscape phone) the bust shrinks, never the text or the
/// buttons.
class BoothOfferCard extends StatelessWidget {
  const BoothOfferCard({
    super.key,
    required this.title,
    required this.bust,
    required this.text,
    required this.goLabel,
    required this.skipLabel,
    required this.onGo,
    required this.onSkip,
  });
  final String title;

  /// The host bust (specs/art.md); null keeps the card text only.
  final String? bust;
  final String text, goLabel, skipLabel;
  final VoidCallback onGo, onSkip;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(Tokens.colorUiPill),
      child: Center(
        child: Container(
          width: _cardW,
          margin: const EdgeInsets.all(Tokens.spaceLg),
          padding: const EdgeInsets.all(Tokens.spaceLg),
          decoration: BoxDecoration(
            color: const Color(Tokens.colorUiSheet),
            borderRadius: BorderRadius.circular(Tokens.radiusButton),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(Tokens.colorUiText),
                  fontSize: Tokens.fontHud,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: Tokens.spaceSm),
              if (bust case final path?)
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: _cardW * hostBustHeight),
                    child: HostBust(path: path, height: _cardW * hostBustHeight, fallback: const SizedBox.shrink()),
                  ),
                ),
              Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(Tokens.colorUiText)),
              ),
              const SizedBox(height: Tokens.spaceMd),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: onGo, child: Text(goLabel)),
              ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(onPressed: onSkip, child: Text(skipLabel)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
