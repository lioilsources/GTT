import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_gen/shared_gen.dart';

import '../l10n/app_localizations.dart';
import 'error_log.dart';

/// "Poslední chyba" of the debug panel (specs/diag.md): the headline, source and time, the top of
/// the stack; Copy puts the whole report on the clipboard, Clear forgets it.
class LastErrorSection extends StatelessWidget {
  const LastErrorSection({super.key, required this.log});

  final ErrorLog log;

  static const _stackLines = 6;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ValueListenableBuilder<ErrorEntry?>(
      valueListenable: log.last,
      builder: (context, e, _) {
        if (e == null) {
          return Text(
            l.lastErrorNone,
            key: const ValueKey('lastErrorNone'),
            style: const TextStyle(color: Color(Tokens.colorUiTextFaint), fontSize: Tokens.fontPanel),
          );
        }
        final top = e.stack.split('\n').where((s) => s.trim().isNotEmpty).take(_stackLines).join('\n');
        const mono = TextStyle(
          color: Color(Tokens.colorUiTextMuted),
          fontSize: Tokens.fontFaint,
          fontFamily: 'monospace',
        );
        return Column(
          key: const ValueKey('lastError'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              e.headline,
              style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontPanel),
            ),
            const SizedBox(height: 2),
            Text('${e.source} · ${e.at.toLocal().toIso8601String()}', style: mono),
            if (top.isNotEmpty) ...[const SizedBox(height: 4), Text(top, style: mono)],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  key: const ValueKey('lastErrorCopy'),
                  icon: const Icon(Icons.copy, size: 16),
                  label: Text(l.lastErrorCopy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: e.report));
                    if (context.mounted) {
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(l.copied)));
                    }
                  },
                ),
                OutlinedButton.icon(
                  key: const ValueKey('lastErrorClear'),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: Text(l.lastErrorClear),
                  onPressed: log.clear,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The banner over the game while its loop keeps throwing (specs/diag.md "Herní smyčka").
class LoopErrorBanner extends StatelessWidget {
  const LoopErrorBanner({super.key, required this.log});

  final ErrorLog log;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: log.loopFailing,
      builder: (context, failing, _) {
        if (!failing) return const SizedBox.shrink();
        final l = AppLocalizations.of(context);
        final e = log.last.value;
        return IgnorePointer(
          child: Container(
            key: const ValueKey('loopErrorBanner'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(Tokens.colorUiNotice),
              borderRadius: BorderRadius.circular(Tokens.radiusPill),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l.loopErrorBanner,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontFaint),
                ),
                if (e != null)
                  Text(
                    e.headline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontFaint),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
