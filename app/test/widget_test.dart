import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:librevoice/l10n/gen/app_localizations.dart';
import 'package:librevoice/ui/dialer.dart';

void main() {
  testWidgets('el marcador compone el número y llama', (tester) async {
    String? called;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Dialer(onCall: (n) async => called = n)),
      ),
    );

    for (final k in ['1', '0', '0', '2']) {
      await tester.tap(find.widgetWithText(FilledButton, k));
    }
    await tester.ensureVisible(find.byIcon(Icons.call));
    await tester.tap(find.byIcon(Icons.call));
    await tester.pump();

    expect(called, '1002');
  });

  testWidgets('mantener el 0 escribe "+"', (tester) async {
    String? called;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Dialer(onCall: (n) async => called = n)),
      ),
    );

    await tester.longPress(find.widgetWithText(FilledButton, '0'));
    for (final k in ['5', '9', '3']) {
      await tester.tap(find.widgetWithText(FilledButton, k));
    }
    await tester.tap(find.byIcon(Icons.call));
    await tester.pump();

    expect(called, '+593');
  });

  testWidgets('el marcador deshabilitado no llama', (tester) async {
    String? called;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Dialer(enabled: false, onCall: (n) async => called = n)),
      ),
    );
    await tester.tap(find.widgetWithText(FilledButton, '5'));
    await tester.ensureVisible(find.byIcon(Icons.call));
    await tester.tap(find.byIcon(Icons.call));
    await tester.pump();
    expect(called, isNull);
  });
}
