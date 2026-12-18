import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:librevoice/core/licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('los avisos de las librerías nativas y de Rust se registran', () async {
    registerThirdPartyLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    final packages = {for (final e in entries) ...e.packages};
    for (final name in ['baresip', 'libre', 'OpenSSL', 'Opus', 'Mozilla CA certificates']) {
      expect(packages, contains(name));
    }
    expect(packages, contains('flutter_rust_bridge (Rust)'));
    final openssl = entries.firstWhere((e) => e.packages.contains('OpenSSL'));
    expect(openssl.paragraphs.map((p) => p.text).join('\n'), contains('Apache License'));
  });
}
