import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:librevoice/core/softphone_controller.dart';
import 'package:librevoice/l10n/gen/app_localizations.dart';
import 'package:librevoice/src/rust/api/softphone.dart' as sip;
import 'package:librevoice/ui/call_view.dart';

CallInfo _ended(int code, String reason, {bool answered = false}) =>
    CallInfo(id: 1, number: '0991234567', incoming: true)
      ..status = sip.CallStatus.disconnected
      ..connectedAt = answered ? DateTime.now() : null
      ..endCode = code
      ..endReason = reason;

Future<void> _show(WidgetTester tester, CallInfo call) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: CallView(controller: SoftphoneController(), call: call),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  test('el código SIP sale una sola vez', () {
    expect(_ended(486, '486 Busy Here').endText, '486 Busy Here');
    expect(_ended(486, 'Busy Here').endText, '486 Busy Here');
    expect(_ended(486, '').endText, '486');
    expect(_ended(0, 'Connection reset by peer').endText, '');
  });

  testWidgets('481 en palabras; los demás, con su código', (tester) async {
    const reason = '481 Call/Transaction Does Not Exist';
    await _show(tester, _ended(481, reason));
    expect(find.text('No se pudo completar la llamada'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _show(tester, _ended(481, reason, answered: true));
    expect(find.text('Llamada finalizada'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _show(tester, _ended(499, '499 Unknown'));
    expect(find.text('Llamada finalizada (499 Unknown)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
