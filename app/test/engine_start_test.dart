import 'dart:io';
import 'dart:isolate';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:librevoice/src/rust/api/softphone.dart' as sip;
import 'package:librevoice/src/rust/frb_generated.dart';

void _busy(SendPort _) {
  var x = 0;
  while (true) {
    x = (x * 31 + 7) & 0xffffff;
  }
}

/// Motor real, sin ventana ni cuentas. Lo corre `scripts/test-engine-start.sh`, que compila la
/// biblioteca y la pasa en `SOFTPHONE_LIB`.
void main() {
  final lib = Platform.environment['SOFTPHONE_LIB'];
  const wait = Duration(seconds: 5);

  group('encender el motor', () {
    setUpAll(() => RustLib.init(externalLibrary: ExternalLibrary.open(lib!)));

    test('al volver ya acepta órdenes, aunque el equipo esté ocupado', () async {
      final load = [for (var i = 0; i < 4; i++) await Isolate.spawn(_busy, ReceivePort().sendPort)];
      addTearDown(() {
        for (final i in load) {
          i.kill(priority: Isolate.immediate);
        }
      });
      for (var i = 0; i < 100; i++) {
        await sip.startEngine(logLevel: 1).timeout(wait);
        final events = sip.engineEvents().listen((_) {});
        await sip.setDnsServers(servers: ['127.0.0.1']);
        await sip.stopEngine().timeout(wait);
        await events.cancel().timeout(wait);
      }
    });

    test('encender otra vez reemplaza el motor y termina los eventos del anterior', () async {
      await sip.startEngine(logLevel: 1).timeout(wait);
      final ended = sip.engineEvents().drain<void>();
      await sip.startEngine(logLevel: 1).timeout(wait);
      await ended.timeout(wait);
      final events = sip.engineEvents().listen((_) {});
      await sip.setDnsServers(servers: ['127.0.0.1']);
      await sip.stopEngine().timeout(wait);
      await events.cancel().timeout(wait);
    });

    test('si no puede encender, lo dice', () async {
      await expectLater(
        sip.startEngine(logLevel: 1, caFile: '/no/existe.pem').timeout(wait),
        throwsA(anything),
      );
    });
  }, skip: lib == null ? 'corre con scripts/test-engine-start.sh' : false);
}
