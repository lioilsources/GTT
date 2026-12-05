import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// One caught error (specs/diag.md): where it came from, when, the message and the stack trace.
@immutable
class ErrorEntry {
  const ErrorEntry({required this.source, required this.at, required this.message, required this.stack});

  /// `flutter`, `platform`, `update` or `render`.
  final String source;
  final DateTime at;
  final String message;
  final String stack;

  /// The text the debug panel copies and the file holds.
  String get report => '[$source] ${at.toIso8601String()}\n$message\n\n$stack';

  /// The first line of the message, for the banner.
  String get headline => message.split('\n').first;

  static ErrorEntry? parse(String text) {
    final nl = text.indexOf('\n');
    final head = nl < 0 ? text : text.substring(0, nl);
    final m = RegExp(r'^\[(\w+)\] (\S+)$').firstMatch(head);
    if (m == null) return null;
    final at = DateTime.tryParse(m.group(2)!);
    if (at == null) return null;
    final rest = nl < 0 ? '' : text.substring(nl + 1);
    final split = rest.indexOf('\n\n');
    return ErrorEntry(
      source: m.group(1)!,
      at: at,
      message: split < 0 ? rest : rest.substring(0, split),
      stack: split < 0 ? '' : rest.substring(split + 2),
    );
  }
}

/// Release diagnostics (specs/diag.md): the last caught error with its stack trace, kept in
/// `last_error.txt` in the app support directory so it survives a restart, shown in the debug
/// panel ("Poslední chyba") and, while the game loop keeps failing, as a banner over the game.
/// Nothing is sent anywhere.
class ErrorLog {
  ErrorLog({Future<Directory> Function()? dir, DateTime Function()? clock})
    : _dir = dir ?? getApplicationSupportDirectory,
      _clock = clock ?? DateTime.now;

  final Future<Directory> Function() _dir;
  final DateTime Function() _clock;

  /// The last error, from this run or (until a new one) the one saved by an earlier run.
  final last = ValueNotifier<ErrorEntry?>(null);

  /// True while the game loop's last frame threw (cleared by the next frame that did not).
  final loopFailing = ValueNotifier<bool>(false);

  Future<void> _write = Future.value();
  String? _lastKey;

  /// Records [error]; the same error repeating every frame is stored once.
  void record(String source, Object error, StackTrace? stack) {
    final message = error.toString();
    final trace = (stack ?? StackTrace.empty).toString();
    final key = '$source|$message|${trace.length > 400 ? trace.substring(0, 400) : trace}';
    if (key == _lastKey) return;
    _lastKey = key;
    final e = ErrorEntry(source: source, at: _clock(), message: message, stack: trace);
    last.value = e;
    debugPrint('ErrorLog ${e.report}');
    _write = _write.then((_) async {
      try {
        final f = await _file();
        await f.writeAsString(e.report, flush: true);
      } catch (_) {
        // No support directory (tests, a sandbox): the in-memory entry still shows.
      }
    });
  }

  final _failing = <String>{};

  /// A game loop frame threw [error] in [source] (`update` or `render`).
  void loopError(String source, Object error, StackTrace stack) {
    record(source, error, stack);
    _failing.add(source);
    loopFailing.value = true;
  }

  /// The [source] part of a game loop frame finished without an error.
  void loopOk(String source) {
    if (_failing.isEmpty || !_failing.remove(source)) return;
    loopFailing.value = _failing.isNotEmpty;
  }

  /// Loads the error saved by an earlier run, unless one was caught already.
  Future<void> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final e = ErrorEntry.parse(await f.readAsString());
      if (e != null) last.value ??= e;
    } catch (_) {}
  }

  /// Forgets the saved error (the debug panel's clear button).
  Future<void> clear() async {
    last.value = null;
    _lastKey = null;
    _failing.clear();
    loopFailing.value = false;
    await _write;
    try {
      final f = await _file();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  /// Waits for pending writes (tests).
  Future<void> flush() => _write;

  Future<File> _file() async => File('${(await _dir()).path}/last_error.txt');

  /// Hooks Flutter's and the platform's error handlers; the previous handlers still run.
  void install() {
    final prevFlutter = FlutterError.onError;
    FlutterError.onError = (details) {
      record('flutter', details.exception, details.stack);
      prevFlutter?.call(details);
    };
    final dispatcher = ui.PlatformDispatcher.instance;
    final prevPlatform = dispatcher.onError;
    dispatcher.onError = (error, stack) {
      record('platform', error, stack);
      return prevPlatform?.call(error, stack) ?? true;
    };
  }
}

/// The app's error log (installed in `main`).
final errorLog = ErrorLog();
