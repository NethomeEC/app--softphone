import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../src/rust/api/softphone.dart' show SipTransport, SrtpPolicy;

export '../src/rust/api/softphone.dart' show SipTransport, SrtpPolicy;

/// Cifrado del audio recomendado para cada transporte: sólo TLS protege las claves SDES.
SrtpPolicy defaultSrtpFor(SipTransport t) =>
    t == SipTransport.tls ? SrtpPolicy.mandatory : SrtpPolicy.optional;

/// Qué quiere el usuario de una cuenta. `away` y `offline` la desregistran; `away` se muestra
/// como "Ausente" para volver con un toque.
enum AccountPresence { online, away, offline }

/// Datos de una cuenta SIP.
class AccountSettings {
  const AccountSettings({
    this.id = '',
    this.name,
    required this.host,
    this.port = 0,
    this.transport = SipTransport.tls,
    required this.extension,
    required this.secret,
    this.authUser,
    this.displayName,
    this.outboundProxy,
    this.srtp = SrtpPolicy.mandatory,
    this.stunServer,
    this.presence = AccountPresence.online,
  });

  /// Identificador local (vacío en una cuenta nueva: se asigna al guardarla).
  final String id;

  /// Nombre que le da el usuario ("Oficina"); si no hay, se muestra `usuario@host`.
  final String? name;
  final String host;

  /// 0 = automático (puerto del transporte o DNS SRV).
  final int port;
  final SipTransport transport;
  final String extension;
  final String secret;
  final String? authUser;
  final String? displayName;
  final String? outboundProxy;
  final SrtpPolicy srtp;
  final String? stunServer;
  final AccountPresence presence;

  /// `usuario@host`.
  String get address => '$extension@$host';

  /// Lo que se muestra en la interfaz.
  String get label => (name?.trim().isNotEmpty ?? false) ? name!.trim() : address;

  AccountSettings copyWith({String? id, String? secret, AccountPresence? presence}) =>
      AccountSettings(
        id: id ?? this.id,
        name: name,
        host: host,
        port: port,
        transport: transport,
        extension: extension,
        secret: secret ?? this.secret,
        authUser: authUser,
        displayName: displayName,
        outboundProxy: outboundProxy,
        srtp: srtp,
        stunServer: stunServer,
        presence: presence ?? this.presence,
      );

  /// Sin la contraseña: eso va al almacén seguro.
  Map<String, Object?> toJson() => {
    'id': id,
    if (name?.isNotEmpty ?? false) 'name': name,
    'host': host,
    'port': port,
    'transport': transport.name,
    'extension': extension,
    if (authUser?.isNotEmpty ?? false) 'authUser': authUser,
    if (displayName?.isNotEmpty ?? false) 'displayName': displayName,
    if (outboundProxy?.isNotEmpty ?? false) 'outboundProxy': outboundProxy,
    'srtp': srtp.name,
    if (stunServer?.isNotEmpty ?? false) 'stun': stunServer,
    'presence': presence.name,
  };

  static AccountSettings? fromJson(Object? json, {String secret = ''}) {
    if (json is! Map) return null;
    final id = json['id'], host = json['host'], ext = json['extension'];
    if (id is! String || id.isEmpty || host is! String || ext is! String) return null;
    final transport = SipTransport.values.asNameMap()[json['transport']] ?? SipTransport.tls;
    return AccountSettings(
      id: id,
      name: json['name'] as String?,
      host: host,
      port: (json['port'] as num?)?.toInt() ?? 0,
      transport: transport,
      extension: ext,
      secret: secret,
      authUser: json['authUser'] as String?,
      displayName: json['displayName'] as String?,
      outboundProxy: json['outboundProxy'] as String?,
      srtp: SrtpPolicy.values.asNameMap()[json['srtp']] ?? defaultSrtpFor(transport),
      stunServer: json['stun'] as String?,
      presence: AccountPresence.values.asNameMap()[json['presence']] ?? AccountPresence.online,
    );
  }

  static String newId() {
    final r = Random.secure();
    return List.generate(8, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }
}

/// Persistencia de las cuentas: datos no sensibles en preferencias (una lista JSON), cada
/// contraseña en el almacén seguro del SO con la clave `sip.secret.<id>`.
class AccountStore {
  static const _kAccounts = 'accounts.list';
  static const _kSelected = 'accounts.selected';
  static String _secretKey(String id) => 'sip.secret.$id';

  // En macOS, sin firma de equipo, el keychain de "data protection" no está
  // disponible; usamos el keychain de login. Revisar al firmar la app.
  final _secure = const FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  /// Todas las cuentas, con su contraseña (vacía si no hay).
  Future<List<AccountSettings>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    await _migrateLegacy(prefs);
    final raw = prefs.getString(_kAccounts);
    if (raw == null) return [];
    final List<Object?> list;
    try {
      list = jsonDecode(raw) as List<Object?>;
    } on FormatException {
      return [];
    }
    final out = <AccountSettings>[];
    for (final item in list) {
      final a = AccountSettings.fromJson(item);
      if (a == null) continue;
      out.add(a.copyWith(secret: await _secure.read(key: _secretKey(a.id)) ?? ''));
    }
    return out;
  }

  Future<String?> loadSelected() async =>
      (await SharedPreferences.getInstance()).getString(_kSelected);

  Future<void> saveSelected(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    id == null ? await prefs.remove(_kSelected) : await prefs.setString(_kSelected, id);
  }

  /// Guarda la lista (sin contraseñas) y la contraseña de [changed], si se da.
  Future<void> saveAll(List<AccountSettings> accounts, {AccountSettings? changed}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAccounts, jsonEncode([for (final a in accounts) a.toJson()]));
    if (changed != null && changed.secret.isNotEmpty) {
      await _secure.write(key: _secretKey(changed.id), value: changed.secret);
    }
  }

  Future<void> deleteSecret(String id) => _secure.delete(key: _secretKey(id));

  /// Versiones con una sola cuenta guardaban `sip.*` sueltos y `sip.secret`.
  Future<void> _migrateLegacy(SharedPreferences prefs) async {
    if (prefs.containsKey(_kAccounts)) return;
    final host = prefs.getString('sip.host');
    final ext = prefs.getString('sip.extension');
    if (host == null || ext == null || ext.isEmpty) return;
    final transport =
        SipTransport.values.asNameMap()[prefs.getString('sip.transport')] ?? SipTransport.tls;
    final a = AccountSettings(
      id: AccountSettings.newId(),
      host: host,
      port: prefs.getInt('sip.port') ?? 0,
      transport: transport,
      extension: ext,
      secret: '',
      authUser: prefs.getString('sip.authUser'),
      displayName: prefs.getString('sip.displayName'),
      outboundProxy: prefs.getString('sip.outboundProxy'),
      srtp: SrtpPolicy.values.asNameMap()[prefs.getString('sip.srtp')] ?? defaultSrtpFor(transport),
      stunServer: prefs.getString('sip.stun'),
    );
    final secret = await _secure.read(key: 'sip.secret');
    if (secret != null && secret.isNotEmpty) {
      await _secure.write(key: _secretKey(a.id), value: secret);
      await _secure.delete(key: 'sip.secret');
    }
    await prefs.setString(_kAccounts, jsonEncode([a.toJson()]));
    await prefs.setString(_kSelected, a.id);
    for (final k in [
      'sip.host',
      'sip.port',
      'sip.transport',
      'sip.extension',
      'sip.authUser',
      'sip.displayName',
      'sip.outboundProxy',
      'sip.srtp',
      'sip.stun',
    ]) {
      await prefs.remove(k);
    }
  }
}
