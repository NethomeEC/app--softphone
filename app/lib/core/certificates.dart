import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Certificado de CA importado por el usuario (p. ej. el de una PBX autofirmada).
class TrustedCertificate {
  TrustedCertificate._(this.der, this.subject, this.notAfter, this.addedAt)
    : sha256 = _fingerprint(der);

  /// DER del certificado.
  final Uint8List der;

  /// CN (o el sujeto completo si no tiene CN).
  final String subject;
  final DateTime? notAfter;
  final DateTime addedAt;

  /// Huella SHA-256 en hexadecimal con `:`.
  final String sha256;

  String get pem {
    final b64 = base64.encode(der);
    final lines = [
      for (var i = 0; i < b64.length; i += 64) b64.substring(i, (i + 64).clamp(0, b64.length)),
    ];
    return '-----BEGIN CERTIFICATE-----\n${lines.join('\n')}\n-----END CERTIFICATE-----\n';
  }

  bool get expired => notAfter != null && notAfter!.isBefore(DateTime.now());

  static String _fingerprint(Uint8List der) =>
      sha256Digest(der).map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(':');

  static List<int> sha256Digest(List<int> data) => crypto.sha256.convert(data).bytes;

  /// Lee uno o varios certificados de un archivo PEM o DER. Lanza [FormatException] si no
  /// hay ninguno válido.
  static List<TrustedCertificate> parse(Uint8List bytes, {DateTime? addedAt}) {
    final now = addedAt ?? DateTime.now();
    final text = latin1.decode(bytes, allowInvalid: true);
    final ders = <Uint8List>[];
    if (text.contains('-----BEGIN CERTIFICATE-----')) {
      final re = RegExp(
        r'-----BEGIN CERTIFICATE-----([A-Za-z0-9+/=\s]+?)-----END CERTIFICATE-----',
      );
      for (final m in re.allMatches(text)) {
        try {
          ders.add(base64.decode(m.group(1)!.replaceAll(RegExp(r'\s'), '')));
        } on FormatException {
          // bloque corrupto: se ignora
        }
      }
    } else {
      ders.add(bytes);
    }
    final certs = <TrustedCertificate>[];
    for (final der in ders) {
      final info = _X509.tryParse(der);
      if (info == null) continue;
      certs.add(TrustedCertificate._(der, info.subject, info.notAfter, now));
    }
    if (certs.isEmpty) throw const FormatException('sin certificados X.509');
    return certs;
  }
}

/// Persistencia de las CAs importadas (no son secretas: JSON en el directorio de soporte).
class CertificateStore {
  CertificateStore({Directory? directory})
    : _directory = directory; // ignore: prefer_initializing_formals

  Directory? _directory;

  Future<Directory> _dir() async => _directory ??= await getApplicationSupportDirectory();

  Future<List<TrustedCertificate>> load() async {
    final file = File('${(await _dir()).path}/trusted_cas.json');
    if (!await file.exists()) return [];
    try {
      final data = jsonDecode(await file.readAsString());
      if (data is! List) return [];
      final out = <TrustedCertificate>[];
      for (final e in data) {
        if (e is! Map || e['der'] is! String) continue;
        try {
          final added = DateTime.tryParse(e['addedAt'] as String? ?? '') ?? DateTime.now();
          out.addAll(TrustedCertificate.parse(base64.decode(e['der'] as String), addedAt: added));
        } on FormatException {
          continue;
        }
      }
      return out;
    } on FormatException {
      return [];
    }
  }

  Future<void> save(List<TrustedCertificate> certs) async {
    final file = File('${(await _dir()).path}/trusted_cas.json');
    final data = [
      for (final c in certs)
        {'der': base64.encode(c.der), 'addedAt': c.addedAt.toUtc().toIso8601String()},
    ];
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(data), flush: true);
    await tmp.rename(file.path);
  }

  /// Escribe el bundle que usa el motor: CAs de Mozilla + las importadas. OpenSSL necesita
  /// una ruta, así que se regenera en cada arranque. Devuelve la ruta.
  Future<String> writeBundle(List<TrustedCertificate> extra) async {
    final mozilla = await rootBundle.loadString('assets/certs/cacert.pem');
    final file = File('${(await _dir()).path}/cacert.pem');
    final buf = StringBuffer(mozilla);
    if (!mozilla.endsWith('\n')) buf.writeln();
    for (final c in extra) {
      buf
        ..writeln('# LibreVoice: ${c.subject} (${c.sha256})')
        ..write(c.pem);
    }
    await file.writeAsString(buf.toString(), flush: true);
    return file.path;
  }
}

/// Lector DER mínimo: sólo lo necesario para mostrar sujeto y caducidad de un X.509.
class _X509 {
  _X509(this.subject, this.notAfter);

  final String subject;
  final DateTime? notAfter;

  static _X509? tryParse(Uint8List der) {
    try {
      final cert = _Der(der, 0);
      if (cert.tag != 0x30 || cert.end != der.length) return null;
      final tbs = _Der(der, cert.contentStart);
      if (tbs.tag != 0x30) return null;
      var p = tbs.contentStart;
      var el = _Der(der, p);
      if (el.tag == 0xA0) {
        p = el.end; // versión explícita
        el = _Der(der, p);
      }
      if (el.tag != 0x02) return null; // número de serie
      final sigAlg = _Der(der, el.end);
      final issuer = _Der(der, sigAlg.end);
      final validity = _Der(der, issuer.end);
      final subject = _Der(der, validity.end);
      if (sigAlg.tag != 0x30 || issuer.tag != 0x30 || validity.tag != 0x30 || subject.tag != 0x30) {
        return null;
      }
      final notBefore = _Der(der, validity.contentStart);
      final notAfter = _Der(der, notBefore.end);
      return _X509(_name(der, subject), _time(der, notAfter));
    } on RangeError {
      return null;
    }
  }

  // Name: SEQUENCE OF SET OF SEQUENCE { OID, valor }.
  static String _name(Uint8List der, _Der name) {
    const labels = {'2.5.4.3': 'CN', '2.5.4.10': 'O', '2.5.4.11': 'OU', '2.5.4.6': 'C'};
    final parts = <String, String>{};
    var p = name.contentStart;
    while (p < name.end) {
      final set = _Der(der, p);
      final atv = _Der(der, set.contentStart);
      final oid = _Der(der, atv.contentStart);
      final value = _Der(der, oid.end);
      final key = labels[_oid(der.sublist(oid.contentStart, oid.end))];
      if (key != null) {
        parts[key] = utf8.decode(der.sublist(value.contentStart, value.end), allowMalformed: true);
      }
      p = set.end;
    }
    if (parts['CN'] != null) return parts['CN']!;
    return parts.entries.map((e) => '${e.key}=${e.value}').join(', ');
  }

  static String _oid(List<int> b) {
    if (b.isEmpty) return '';
    final out = [b[0] ~/ 40, b[0] % 40];
    var v = 0;
    for (final x in b.skip(1)) {
      v = (v << 7) | (x & 0x7F);
      if (x & 0x80 == 0) {
        out.add(v);
        v = 0;
      }
    }
    return out.join('.');
  }

  static DateTime? _time(Uint8List der, _Der t) {
    final s = ascii.decode(der.sublist(t.contentStart, t.end), allowInvalid: true);
    // UTCTime (0x17): AAMMDDhhmmssZ; GeneralizedTime (0x18): AAAAMMDDhhmmssZ.
    final yearDigits = t.tag == 0x17 ? 2 : 4;
    final m = RegExp('^(\\d{$yearDigits})(\\d{2})(\\d{2})(\\d{2})(\\d{2})(\\d{2})?Z\$')
        .firstMatch(s);
    if (m == null) return null;
    var year = int.parse(m.group(1)!);
    if (t.tag == 0x17) year += year < 50 ? 2000 : 1900; // UTCTime
    return DateTime.utc(
      year,
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
      int.parse(m.group(4)!),
      int.parse(m.group(5)!),
      int.parse(m.group(6) ?? '0'),
    );
  }
}

class _Der {
  factory _Der(Uint8List b, int start) {
    final tag = b[start];
    var p = start + 1;
    var len = b[p++];
    if (len & 0x80 != 0) {
      final n = len & 0x7F;
      if (n == 0 || n > 4) throw RangeError('longitud DER no soportada');
      len = 0;
      for (var i = 0; i < n; i++) {
        len = (len << 8) | b[p++];
      }
    }
    if (p + len > b.length) throw RangeError('DER truncado');
    return _Der._(tag, p, p + len);
  }

  _Der._(this.tag, this.contentStart, this.end);

  final int tag;
  final int contentStart;
  final int end;
}
