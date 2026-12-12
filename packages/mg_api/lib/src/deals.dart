import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_gen/shared_gen.dart';

import 'contract.dart';
import 'shell.dart';

/// Timing of the card and tile games played in deals (domino, skat, truco): NPCs answer after a
/// pause and wait while the game is paused, the last card stays visible before the sheet between
/// deals, and the end waits a moment before the result screen.
mixin DealTurns<W extends StatefulWidget> on State<W> {
  static const _hold = Duration(milliseconds: 900);

  Timer? _turn, _sheet;
  bool _due = false;

  ShellController get shell;

  /// Seconds before the next NPC move.
  double get thinkS;

  /// True when an NPC is to decide.
  bool get aiTurn;

  /// True when the rules wait for the player on the sheet between deals.
  bool get waiting;

  /// Plays one NPC move (must end with [after]).
  void aiMove();

  /// Outcome of a finished game, else null.
  RulesOutcome? get outcome;

  /// A line under the result title, or ''.
  String get resultNote => '';

  /// The sheet between deals may be drawn now.
  bool get sheetDue => waiting && _due;

  /// Call after the first build and after every applied move.
  void after() {
    _turn?.cancel();
    _sheet?.cancel();
    if (!mounted) return;
    _due = false;
    final o = outcome;
    if (o != null) {
      _turn = Timer(_hold, () {
        if (mounted) shell.finish(o, note: resultNote);
      });
    } else if (waiting) {
      _sheet = Timer(_hold, () {
        if (mounted) setState(() => _due = true);
      });
    } else if (aiTurn) {
      _turn = Timer(Duration(milliseconds: (thinkS * 1000).round()), _tick);
    }
  }

  void _tick() {
    if (!mounted) return;
    if (shell.paused) {
      _turn = Timer(const Duration(milliseconds: 200), _tick);
      return;
    }
    aiMove();
  }

  /// Stops everything (the time cap ended the game).
  void stopTurns() {
    _turn?.cancel();
    _sheet?.cancel();
  }

  @override
  void dispose() {
    stopTurns();
    super.dispose();
  }
}

/// A signed number with a real minus.
String signed(int n, {bool plus = false}) => n < 0
    ? '−${-n}'
    : plus && n > 0
    ? '+$n'
    : '$n';

/// Big button of a deal game: accent for the main choice, outlined ([ghost]) for the others.
class DealButton extends StatelessWidget {
  const DealButton({super.key, required this.child, required this.onTap, this.ghost = false, this.compact = false});

  final Widget child;
  final VoidCallback? onTap;
  final bool ghost, compact;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(0, compact ? 40 : 46)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: Tokens.spaceXs, vertical: compact ? Tokens.spaceXs : Tokens.spaceSm),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radiusButton))),
      textStyle: WidgetStatePropertyAll(
        DefaultTextStyle.of(context).style.copyWith(fontSize: compact ? 14 : 16, fontWeight: FontWeight.w700),
      ),
    );
    final label = DefaultTextStyle.merge(textAlign: TextAlign.center, child: child);
    return ghost
        ? OutlinedButton(
            onPressed: onTap,
            style: style.copyWith(
              foregroundColor: const WidgetStatePropertyAll(Color(Tokens.colorUiText)),
              side: const WidgetStatePropertyAll(BorderSide(color: Color(Tokens.colorUiTextFaint))),
            ),
            child: label,
          )
        : FilledButton(
            onPressed: onTap,
            style: style.copyWith(
              foregroundColor: const WidgetStatePropertyAll(Color(Tokens.colorUiBackground)),
              backgroundColor: WidgetStateProperty.resolveWith(
                (s) => Color(s.contains(WidgetState.disabled) ? Tokens.colorUiTextFaint : Tokens.colorBrandAccent),
              ),
            ),
            child: label,
          );
  }
}

/// The sheet between two deals: headline, lines, optional rows and one button. It covers the table,
/// not the hand; on a low table it shrinks so the button never leaves the screen.
class DealSheet extends StatelessWidget {
  const DealSheet({
    super.key,
    required this.title,
    this.lines = const [],
    this.rows = const [],
    required this.button,
    required this.onTap,
  });

  final String title, button;
  final List<String> lines;
  final List<Widget> rows;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: const Color(Tokens.colorUiBackground).withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
    ),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(Tokens.spaceSm),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: Tokens.spaceXs,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: 21, fontWeight: FontWeight.w800),
            ),
            for (final l in lines)
              Text(
                l,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: 16),
              ),
            ...rows,
            SizedBox(
              width: 280,
              child: DealButton(key: const ValueKey('deal-next'), onTap: onTap, child: Text(button)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Phone held sideways: the table goes to the left, everything else to the right.
bool dealWide(BoxConstraints c) => c.maxWidth > c.maxHeight * 1.2 && c.maxHeight < 560;
