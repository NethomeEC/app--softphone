import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nethome_softphone/ui/dialer.dart';

void main() {
  testWidgets('el marcador compone el número y llama', (tester) async {
    String? called;
    await tester.pumpWidget(
      MaterialApp(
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

  testWidgets('el marcador deshabilitado no llama', (tester) async {
    String? called;
    await tester.pumpWidget(
      MaterialApp(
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
