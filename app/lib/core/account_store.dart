import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../src/rust/api/softphone.dart' show SipTransport, SrtpPolicy;

export '../src/rust/api/softphone.dart' show SipTransport, SrtpPolicy;

/// Cifrado del audio recomendado para cada transporte: sólo TLS protege las claves SDES.
SrtpPolicy defaultSrtpFor(SipTransport t) =>
    t == SipTransport.tls ? SrtpPolicy.mandatory : SrtpPolicy.optional;

/// Datos de una cuenta SIP.
class AccountSettings {
  const AccountSettings({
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
  });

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

  AccountSettings copyWith({String? secret}) => AccountSettings(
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
  );
}

/// Persistencia: datos no sensibles en preferencias, la contraseña en el almacén seguro del SO.
class AccountStore {
  static const _kHost = 'sip.host';
  static const _kPort = 'sip.port';
  static const _kTransport = 'sip.transport';
  static const _kExtension = 'sip.extension';
  static const _kAuthUser = 'sip.authUser';
  static const _kDisplayName = 'sip.displayName';
  static const _kOutbound = 'sip.outboundProxy';
  static const _kSrtp = 'sip.srtp';
  static const _kStun = 'sip.stun';
  static const _kSecret = 'sip.secret';

  // En macOS, sin firma de equipo, el keychain de "data protection" no está
  // disponible; usamos el keychain de login. Revisar al firmar la app.
  final _secure = const FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  Future<AccountSettings?> load() async {
    final draft = await loadDraft();
    if (draft == null || draft.extension.isEmpty) return null;
    final secret = await _secure.read(key: _kSecret);
    if (secret == null || secret.isEmpty) return null;
    return draft.copyWith(secret: secret);
  }

  /// Datos guardados sin la contraseña (para rellenar el formulario).
  Future<AccountSettings?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString(_kHost);
    if (host == null) return null;
    final transport =
        SipTransport.values.asNameMap()[prefs.getString(_kTransport)] ??
        SipTransport.tls; // cuentas de versiones anteriores: sólo TLS
    return AccountSettings(
      host: host,
      port: prefs.getInt(_kPort) ?? 0,
      transport: transport,
      extension: prefs.getString(_kExtension) ?? '',
      secret: '',
      authUser: prefs.getString(_kAuthUser),
      displayName: prefs.getString(_kDisplayName),
      outboundProxy: prefs.getString(_kOutbound),
      srtp: SrtpPolicy.values.asNameMap()[prefs.getString(_kSrtp)] ?? defaultSrtpFor(transport),
      stunServer: prefs.getString(_kStun),
    );
  }

  Future<void> save(AccountSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    Future<void> optional(String key, String? value) async {
      if (value != null && value.isNotEmpty) {
        await prefs.setString(key, value);
      } else {
        await prefs.remove(key);
      }
    }

    await prefs.setString(_kHost, s.host);
    await prefs.setInt(_kPort, s.port);
    await prefs.setString(_kTransport, s.transport.name);
    await prefs.setString(_kExtension, s.extension);
    await prefs.setString(_kSrtp, s.srtp.name);
    await optional(_kAuthUser, s.authUser);
    await optional(_kDisplayName, s.displayName);
    await optional(_kOutbound, s.outboundProxy);
    await optional(_kStun, s.stunServer);
    await _secure.write(key: _kSecret, value: s.secret);
  }

  Future<void> clearSecret() => _secure.delete(key: _kSecret);
}
