import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Avisos de licencia de lo que va compilado en la app y no es un paquete de Flutter (baresip,
/// libre, OpenSSL, Opus, CAs de Mozilla, crates de Rust). Los genera
/// `scripts/third-party-licenses.py`; salen junto a los de Flutter en "Ver licencias".
void registerThirdPartyLicenses() => LicenseRegistry.addLicense(_load);

Stream<LicenseEntry> _load() async* {
  final raw = await rootBundle.loadString('assets/licenses/third_party.json');
  for (final e in jsonDecode(raw) as List<Object?>) {
    final m = e! as Map<String, Object?>;
    yield LicenseEntryWithLineBreaks([
      for (final p in m['packages']! as List<Object?>) p! as String,
    ], m['text']! as String);
  }
}
