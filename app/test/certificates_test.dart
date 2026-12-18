import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:librevoice/core/certificates.dart';

const _fingerprint =
    '71:C3:B1:7F:D1:6A:B5:FB:E5:D3:F9:7E:F4:10:7A:0B:E0:FC:13:D7:69:29:4A:C9:B9:00:CB:99:7B:B1:41:2A';

void main() {
  final pem = File('test/fixtures/pbx-ca.pem').readAsBytesSync();
  final der = File('test/fixtures/pbx-ca.der').readAsBytesSync();

  test('lee un certificado PEM: sujeto, caducidad y huella', () {
    final certs = TrustedCertificate.parse(pem);
    expect(certs, hasLength(1));
    final c = certs.single;
    expect(c.subject, 'PBX Prueba CA');
    expect(c.notAfter?.year, 2036);
    expect(c.sha256, _fingerprint);
    expect(c.expired, isFalse);
  });

  test('lee el mismo certificado en DER y lo reexporta en PEM', () {
    final c = TrustedCertificate.parse(der).single;
    expect(c.sha256, _fingerprint);
    expect(
      TrustedCertificate.parse(Uint8List.fromList(c.pem.codeUnits)).single.sha256,
      _fingerprint,
    );
  });

  test('varios certificados en un mismo PEM', () {
    final two = Uint8List.fromList([...pem, ...pem]);
    expect(TrustedCertificate.parse(two), hasLength(2));
  });

  test('rechaza archivos que no son certificados', () {
    expect(
      () => TrustedCertificate.parse(Uint8List.fromList('hola'.codeUnits)),
      throwsFormatException,
    );
    expect(
      () => TrustedCertificate.parse(
        Uint8List.fromList(
          '-----BEGIN CERTIFICATE-----\nAAAA\n-----END CERTIFICATE-----'.codeUnits,
        ),
      ),
      throwsFormatException,
    );
  });

  test('guarda y recupera las CAs importadas', () async {
    final dir = await Directory.systemTemp.createTemp('cas');
    addTearDown(() => dir.delete(recursive: true));
    final store = CertificateStore(directory: dir);
    expect(await store.load(), isEmpty);
    await store.save(TrustedCertificate.parse(pem));
    final loaded = await store.load();
    expect(loaded.single.sha256, _fingerprint);
  });
}
