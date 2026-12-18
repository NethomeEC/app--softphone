// Dos cuentas registradas a la vez contra el registrar local de scripts/testing:
// la llamada entrante llega por la segunda, el historial lo recuerda, "ausente" la
// desregistra y entonces no se puede llamar por ella.
//
//   registrar: fake_registrar.py <cert> <key> 5075 --invite --invite-after 6 --invite-user 208
//   flutter test integration_test/multi_account_test.dart -d <dispositivo> \
//     --dart-define=FAKE_PBX_CA=<pem en base64> --dart-define=FAKE_PBX_PORT=5075
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:librevoice/core/account_store.dart';
import 'package:librevoice/core/softphone_controller.dart';
import 'package:librevoice/main.dart';
import 'package:librevoice/src/rust/frb_generated.dart';

import 'test_stores.dart';

const _ca = String.fromEnvironment('FAKE_PBX_CA');
const _port = int.fromEnvironment('FAKE_PBX_PORT', defaultValue: 5075);

Future<void> _until(WidgetTester tester, bool Function() done, {int seconds = 20}) async {
  for (var i = 0; i < seconds * 10 && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

AccountSettings _account(String ext, String name) => AccountSettings(
  name: name,
  host: 'localhost',
  port: _port,
  transport: SipTransport.tls,
  extension: ext,
  secret: 'test',
  srtp: SrtpPolicy.disabled,
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await RustLib.init());

  testWidgets('dos cuentas: entrante por la segunda, ausente desregistra', (tester) async {
    final c = await isolatedController();
    await tester.pumpWidget(SoftphoneApp(controller: c));
    await c.start();
    await c.importCertificates(base64.decode(_ca));
    await c.connect(_account('207', 'Oficina'));
    await c.connect(_account('208', 'Casa'));
    expect(c.accounts.map((a) => a.label), ['Oficina', 'Casa']);
    // Una cuenta nueva pasa a ser la seleccionada.
    expect(c.account!.label, 'Casa');
    final office = c.accounts.first, home = c.accounts.last;

    await _until(
      tester,
      () =>
          c.statusOf(office.id).registration == RegistrationView.registered &&
          c.statusOf(home.id).registration == RegistrationView.registered,
    );
    expect(c.statusOf(office.id).registration, RegistrationView.registered);
    expect(c.statusOf(home.id).registration, RegistrationView.registered);

    await c.selectAccount(office.id);
    expect(c.account!.label, 'Oficina');

    // La centralita llama a la 208 ("Casa"): la llamada debe entrar por esa cuenta.
    await _until(tester, () => c.call != null, seconds: 20);
    expect(c.call, isNotNull);
    expect(c.call!.accountId, home.id);
    await c.reject();
    await _until(tester, () => c.call?.ended ?? false, seconds: 10);
    expect(c.history.first.accountId, home.id);
    c.dismissCall();

    // Ausente: se desregistra y no se puede llamar por ella, ni por defecto.
    await c.setPresence(home.id, AccountPresence.away);
    expect(c.accountById(home.id)!.presence, AccountPresence.away);
    expect(c.statusOf(home.id).engineId, isNull);
    final err = await c.dial('1003', accountId: home.id);
    expect(err, isA<DialAccountOffline>());
    expect(c.statusOf(office.id).registration, RegistrationView.registered);

    // Volver a conectarla la registra de nuevo.
    await c.setPresence(home.id, AccountPresence.online);
    await _until(tester, () => c.statusOf(home.id).registration == RegistrationView.registered);
    expect(c.statusOf(home.id).registration, RegistrationView.registered);

    await c.deleteAccount(home.id);
    await c.deleteAccount(office.id);
    expect(c.accounts, isEmpty);
  }, skip: _ca.isEmpty);
}
