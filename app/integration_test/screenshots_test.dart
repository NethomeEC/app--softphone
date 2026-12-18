// Recorre las pantallas con datos de ejemplo para capturarlas (auditoría de diseño y fichas de
// las tiendas). Lo lanza scripts/screenshots.sh, que hace la captura al ver cada
// "LIBREVOICE-SHOT <nombre>" y arranca el registrar local con una llamada entrante tardía.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:librevoice/core/account_store.dart';
import 'package:librevoice/core/call_history.dart';
import 'package:librevoice/core/contacts.dart';
import 'package:librevoice/core/softphone_controller.dart';
import 'package:librevoice/main.dart';
import 'package:librevoice/ui/home_screen.dart' show AccountStatusTitle;
import 'package:librevoice/src/rust/frb_generated.dart';

import 'test_stores.dart';

const _ca = String.fromEnvironment('FAKE_PBX_CA');
const _port = int.fromEnvironment('FAKE_PBX_PORT', defaultValue: 5074);

Future<void> _until(WidgetTester tester, bool Function() done, {int seconds = 20}) async {
  for (var i = 0; i < seconds * 10 && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Toca y espera a que termine la transición.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await _until(tester, () => false, seconds: 1);
}

Future<void> _back(WidgetTester tester) async {
  // pageBack() busca el botón de Cupertino en macOS/iOS; la app usa el de Material.
  await tester.tap(find.byType(BackButton).last);
  await _until(tester, () => false, seconds: 1);
}

/// Deja la pantalla quieta mientras el script la captura.
Future<void> _shot(WidgetTester tester, String name) async {
  await _until(tester, () => false, seconds: 1); // que terminen las animaciones
  debugPrint('LIBREVOICE-SHOT $name');
  await _until(tester, () => false, seconds: 3);
}

List<CallRecord> _history(DateTime now) {
  DateTime at(int daysAgo, int h, int m) => DateTime(now.year, now.month, now.day - daysAgo, h, m);
  return [
    CallRecord(
      number: '207',
      direction: CallDirection.incoming,
      result: CallResult.answered,
      startedAt: at(0, 10, 42),
      duration: const Duration(minutes: 3, seconds: 20),
      secure: true,
    ),
    CallRecord(
      number: '0991234567',
      direction: CallDirection.incoming,
      result: CallResult.missed,
      startedAt: at(0, 9, 15),
    ),
    CallRecord(
      number: '1003',
      direction: CallDirection.outgoing,
      result: CallResult.answered,
      startedAt: at(1, 12, 5),
      duration: const Duration(minutes: 12, seconds: 4),
      secure: true,
    ),
    CallRecord(
      number: '0987654321',
      direction: CallDirection.outgoing,
      result: CallResult.failed,
      startedAt: at(2, 17, 30),
      reason: '486 Busy Here',
    ),
    CallRecord(
      number: '1500',
      name: 'Soporte',
      direction: CallDirection.incoming,
      result: CallResult.rejected,
      startedAt: at(5, 8, 50),
    ),
  ];
}

const _contacts = [
  Contact(id: 'c1', name: 'Ana Pérez', numbers: ['207', '+593 99 765 4321'], favorite: true),
  Contact(id: 'c2', name: 'Bruno Díaz', numbers: ['1003']),
  Contact(id: 'c3', name: 'Carla Mendoza', numbers: ['1010', '0987650000']),
  Contact(id: 'c4', name: 'Recepción', numbers: ['100'], favorite: true),
  Contact(id: 'c5', name: 'Diego Salazar', numbers: ['1020']),
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await RustLib.init());

  testWidgets('capturas de las pantallas', (tester) async {
    final controller = await isolatedController();
    await tester.runAsync(() async {
      await controller.historyStore.save(_history(DateTime.now()));
      await controller.contacts.store.save(_contacts);
    });
    await tester.pumpWidget(SoftphoneApp(controller: controller));
    await controller.start();
    await controller.importCertificates(base64.decode(_ca));
    await controller.connect(
      const AccountSettings(
        name: 'Oficina',
        host: 'localhost',
        port: _port,
        transport: SipTransport.tls,
        extension: '207',
        secret: 'test',
        displayName: 'Ana Pérez',
        srtp: SrtpPolicy.disabled,
      ),
    );
    // Segunda cuenta, ausente: se ve en el menú del título.
    await controller.connect(
      const AccountSettings(
        name: 'Casa',
        host: 'localhost',
        port: _port,
        transport: SipTransport.tls,
        extension: '208',
        secret: 'test',
        srtp: SrtpPolicy.disabled,
      ),
    );
    await controller.setPresence(controller.accounts.last.id, AccountPresence.away);
    await controller.selectAccount(controller.accounts.first.id);
    await _until(tester, () => controller.registration == RegistrationView.registered);
    expect(controller.registration, RegistrationView.registered);
    controller.markMissedSeen(); // sin badge en la primera captura… se vuelve a ver en Recientes
    await _shot(tester, '01-teclado');

    await _tap(tester, find.byType(AccountStatusTitle));
    await _shot(tester, '01b-cuentas');
    await tester.tapAt(const Offset(10, 10)); // cierra la hoja
    await _until(tester, () => false, seconds: 1);

    await tester.tap(find.text('1'));
    await tester.tap(find.text('0'));
    await tester.pump();
    await _shot(tester, '02-sugerencias');
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byIcon(Icons.backspace_outlined));
    }

    await _tap(tester, find.byIcon(Icons.history));
    await _shot(tester, '03-recientes');

    await _tap(tester, find.byIcon(Icons.contacts_outlined));
    await _shot(tester, '04-contactos');

    await _tap(tester, find.byIcon(Icons.person_add_alt_1));
    await _shot(tester, '05-nuevo-contacto');
    await _back(tester);

    await _tap(tester, find.byIcon(Icons.settings_outlined));
    await _shot(tester, '06-ajustes');

    await _tap(tester, find.byIcon(Icons.manage_accounts_outlined));
    await _shot(tester, '07-cuenta');
    await _back(tester);
    await _back(tester);

    // La centralita de prueba llama pasados unos segundos (--invite-after).
    await _until(tester, () => controller.call != null, seconds: 90);
    expect(controller.call, isNotNull);
    await _shot(tester, '08-entrante');

    await controller.answer();
    await _until(tester, () => controller.call?.connectedAt != null, seconds: 10);
    await _until(tester, () => false, seconds: 4); // que el contador avance
    await _shot(tester, '09-en-curso');

    await _tap(tester, find.byIcon(Icons.dialpad));
    await _shot(tester, '10-teclado-dtmf');
    await _tap(tester, find.byIcon(Icons.keyboard_arrow_down));

    await _tap(tester, find.byIcon(Icons.phone_forwarded_outlined));
    await tester.enterText(find.byType(TextField).last, '1003');
    await _shot(tester, '11-transferir');
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)),
    );
    await tester.pump(const Duration(milliseconds: 500));

    await controller.hangup();
    await _until(tester, () => controller.call?.ended ?? false, seconds: 10);
    debugPrint('LIBREVOICE-SHOT 12-fin'); // antes de que se cierre sola (2,5 s)
    await _until(tester, () => false, seconds: 1);
    // Vuelve sola a la pantalla principal.
    await _until(tester, () => controller.call == null, seconds: 10);
    expect(controller.call, isNull);
    await controller.logout();
  }, skip: _ca.isEmpty);
}
