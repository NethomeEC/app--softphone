import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Datos de la cuenta SIP introducidos a mano (v1).
class AccountSettings {
  const AccountSettings({
    required this.host,
    required this.port,
    required this.extension,
    required this.secret,
    this.displayName,
  });

  final String host;
  final int port;
  final String extension;
  final String secret;
  final String? displayName;
}

/// Persistencia: datos no sensibles en preferencias, el secret en el almacén seguro del SO.
class AccountStore {
  static const _kHost = 'sip.host';
  static const _kPort = 'sip.port';
  static const _kExtension = 'sip.extension';
  static const _kDisplayName = 'sip.displayName';
  static const _kSecret = 'sip.secret';

  // En macOS, sin firma de equipo, el keychain de "data protection" no está
  // disponible; usamos el keychain de login. Revisar al firmar la app.
  final _secure = const FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  Future<AccountSettings?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString(_kHost);
    final extension = prefs.getString(_kExtension);
    if (host == null || extension == null) return null;
    final secret = await _secure.read(key: _kSecret);
    if (secret == null || secret.isEmpty) return null;
    return AccountSettings(
      host: host,
      port: prefs.getInt(_kPort) ?? 5061,
      extension: extension,
      secret: secret,
      displayName: prefs.getString(_kDisplayName),
    );
  }

  /// Datos guardados sin el secret (para rellenar el formulario).
  Future<AccountSettings?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString(_kHost);
    if (host == null) return null;
    return AccountSettings(
      host: host,
      port: prefs.getInt(_kPort) ?? 5061,
      extension: prefs.getString(_kExtension) ?? '',
      secret: '',
      displayName: prefs.getString(_kDisplayName),
    );
  }

  Future<void> save(AccountSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kHost, s.host);
    await prefs.setInt(_kPort, s.port);
    await prefs.setString(_kExtension, s.extension);
    if (s.displayName?.isNotEmpty ?? false) {
      await prefs.setString(_kDisplayName, s.displayName!);
    } else {
      await prefs.remove(_kDisplayName);
    }
    await _secure.write(key: _kSecret, value: s.secret);
  }

  Future<void> clearSecret() => _secure.delete(key: _kSecret);
}
