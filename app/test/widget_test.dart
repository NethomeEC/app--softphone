import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:librevoice/l10n/gen/app_localizations.dart';
import 'package:librevoice/ui/dialer.dart';

Widget _app(Widget dialer) => MaterialApp(
  locale: const Locale('es'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: dialer),
);

void _mockClipboard(WidgetTester tester, String? text) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
    call,
  ) async {
    if (call.method == 'Clipboard.getData') return text == null ? null : {'text': text};
    return null;
  });
}

void main() {
  test('normaliza números pegados', () {
    expect(normalizeDialInput('+593 (99) 123-4567'), '+593991234567');
    expect(normalizeDialInput(' tel:099.123.4567 '), '0991234567');
    expect(normalizeDialInput('207'), '207');
    expect(normalizeDialInput('*72#'), '*72#');
    expect(normalizeDialInput('Llámame al 0991234567'), isNull);
    expect(normalizeDialInput('59+3'), isNull);
    expect(normalizeDialInput('   '), isNull);
  });

  testWidgets('teclado físico y numpad marcan, borran y llaman con Intro', (tester) async {
    String? called;
    await tester.pumpWidget(_app(Dialer(onCall: (n) async => called = n)));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.numpadAdd);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpad5);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit9);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpad3);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpadAdd); // "+" sólo al principio
    await tester.sendKeyEvent(LogicalKeyboardKey.numpad7);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
    await tester.pump();
    expect(called, '+593');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('+593'), findsNothing);
  });

  testWidgets('Ctrl+V pega un número y avisa si no lo es', (tester) async {
    String? called;
    await tester.pumpWidget(_app(Dialer(onCall: (n) async => called = n)));
    await tester.pump();

    _mockClipboard(tester, '+593 (99) 123-4567');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(called, '+593991234567');

    _mockClipboard(tester, 'hola');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    expect(find.text('El portapapeles no contiene un número.'), findsOneWidget);
    expect(find.text('+593991234567'), findsOneWidget);
  });

  testWidgets('el teclado físico envía tonos DTMF en llamada', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_app(Dialer(onKey: sent.add)));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.numpad1);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpadMultiply);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpadAdd); // no es un tono
    await tester.sendKeyEvent(LogicalKeyboardKey.enter); // no llama
    expect(sent, ['1', '*']);
  });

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
