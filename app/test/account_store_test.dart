import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:librevoice/core/account_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('migra la cuenta única de versiones anteriores, con su contraseña', () async {
    SharedPreferences.setMockInitialValues({
      'sip.host': 'pbx.ejemplo.com',
      'sip.extension': '207',
      'sip.transport': 'tls',
      'sip.port': 5061,
    });
    FlutterSecureStorage.setMockInitialValues({'sip.secret': 's3cret'});
    final store = AccountStore();

    final accounts = await store.loadAll();
    expect(accounts, hasLength(1));
    final a = accounts.single;
    expect(a.address, '207@pbx.ejemplo.com');
    expect(a.port, 5061);
    expect(a.secret, 's3cret');
    expect(a.presence, AccountPresence.online);
    expect(await store.loadSelected(), a.id);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sip.host'), isNull);
    expect(await const FlutterSecureStorage().read(key: 'sip.secret'), isNull);
    // Una segunda carga no vuelve a migrar.
    expect(await store.loadAll(), hasLength(1));
  });

  test('guarda varias cuentas con nombre, estado y contraseña por separado', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final store = AccountStore();
    final office = AccountSettings(
      id: AccountSettings.newId(),
      name: 'Oficina',
      host: 'pbx.ejemplo.com',
      extension: '207',
      secret: 'uno',
    );
    final home = AccountSettings(
      id: AccountSettings.newId(),
      host: 'voip.proveedor.net',
      transport: SipTransport.udp,
      srtp: SrtpPolicy.optional,
      extension: '5550001',
      secret: 'dos',
      presence: AccountPresence.away,
    );
    await store.saveAll([office], changed: office);
    await store.saveAll([office, home], changed: home);

    final loaded = await store.loadAll();
    expect(loaded.map((a) => a.label), ['Oficina', '5550001@voip.proveedor.net']);
    expect(loaded.map((a) => a.secret), ['uno', 'dos']);
    expect(loaded.last.presence, AccountPresence.away);
    expect(loaded.last.transport, SipTransport.udp);

    await store.deleteSecret(home.id);
    expect((await store.loadAll()).last.secret, '');
  });
}
