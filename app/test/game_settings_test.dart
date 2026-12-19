import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/game/game_settings.dart';
import 'package:shared_gen/shared_gen.dart';

/// Settings → Hra: the traffic switch (specs/traffic.md v8 "Vypínač provozu").
void main() {
  test('game_settings.json: traffic on unless the file says false', () {
    expect(parseTrafficOn(null), isTrue);
    expect(parseTrafficOn(''), isTrue);
    expect(parseTrafficOn('{"traffic": "no"}'), isTrue);
    expect(parseTrafficOn('[]'), isTrue);
    expect(parseTrafficOn('{"traffic": true}'), isTrue);
    expect(parseTrafficOn('{"traffic": false}'), isFalse);
  });

  test('the switch is stored and read back', () async {
    final dir = await Directory.systemTemp.createTemp('game_settings');
    final a = GameSettings(dir: () async => dir);
    var calls = 0;
    a.addListener(() => calls++);
    a.traffic = false;
    a.traffic = false;
    expect(calls, 1);
    await a.saved;
    final b = GameSettings(dir: () async => dir);
    expect(b.traffic, isTrue);
    await b.load();
    expect(b.traffic, isFalse);
    await dir.delete(recursive: true);
  });

  testWidgets('Settings: the Hra block, a tap turns the traffic off', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('game_settings');
    final s = GameSettings(dir: () async => tmp);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('cs'),
        supportedLocales: const [Locale('cs'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: GameSettingsSection(settings: s)),
      ),
    );
    expect(find.text(tr('cs', MessageKey.settingGameTitle)), findsOneWidget);
    expect(find.text(tr('cs', MessageKey.settingTraffic)), findsOneWidget);
    expect(find.text(tr('cs', MessageKey.settingTrafficHint)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('setting_traffic')));
    await tester.pump();
    expect(s.traffic, isFalse);
  });
}
