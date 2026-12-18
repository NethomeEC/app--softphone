// Llamada entrante de extremo a extremo contra el registrar local de scripts/testing.
// Lo lanza scripts/test-android-incoming.sh, que pasa la CA de prueba en FAKE_PBX_CA.
// Con FAKE_PBX_TRANSFER=true contesta y prueba la transferencia ciega (el registrar debe
// colgar tarde: --bye-after 30).
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:librevoice/core/account_store.dart';
import 'package:librevoice/core/call_history.dart';
import 'package:librevoice/core/call_integration.dart';
import 'package:librevoice/core/softphone_controller.dart';
import 'package:librevoice/main.dart';
import 'package:librevoice/src/rust/frb_generated.dart';

import 'test_stores.dart';

const _ca = String.fromEnvironment('FAKE_PBX_CA');
const _port = int.fromEnvironment('FAKE_PBX_PORT', defaultValue: 5073);
const _answer = bool.fromEnvironment('FAKE_PBX_ANSWER');
const _transfer = bool.fromEnvironment('FAKE_PBX_TRANSFER');

Future<void> _until(WidgetTester tester, bool Function() done, {int seconds = 20}) async {
  for (var i = 0; i < seconds * 10 && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await RustLib.init());

  testWidgets(
    _transfer
        ? 'contesta y transfiere (primero a un destino que falla)'
        : _answer
        ? 'contesta, usa el altavoz y el otro extremo cuelga'
        : 'recibe una llamada entrante y la rechaza',
    (tester) async {
      final controller = await isolatedController();
      await tester.pumpWidget(SoftphoneApp(controller: controller));
      await controller.start();
      await controller.importCertificates(base64.decode(_ca));
      await controller.connect(
        const AccountSettings(
          host: 'localhost',
          port: _port,
          transport: SipTransport.tls,
          extension: '207',
          secret: 'test',
          srtp: SrtpPolicy.disabled,
        ),
      );

      await _until(tester, () => controller.registration == RegistrationView.registered);
      expect(controller.registration, RegistrationView.registered);

      await _until(tester, () => controller.call != null);
      final call = controller.call!;
      expect(call.ringing, isTrue);
      expect(call.number, '1002');
      expect(call.name, 'Ana Prueba');

      // Tiempo para que el script compruebe Telecom y la notificación.
      debugPrint('LIBREVOICE-RINGING');
      await tester.pump(const Duration(seconds: _answer || _transfer ? 3 : 8));

      if (_transfer) {
        await controller.answer();
        await _until(tester, () => controller.call?.connectedAt != null, seconds: 10);
        expect(controller.call!.connectedAt, isNotNull);

        // La centralita de prueba contesta 404 al destino "404": la llamada sigue.
        expect(await controller.transfer('404'), isNull);
        await _until(tester, () => controller.call?.transferError != null, seconds: 10);
        expect(controller.call!.transferError, contains('404'));
        expect(controller.call!.ended, isFalse);
        expect(controller.call!.transferringTo, isNull);

        expect(await controller.transfer('1003'), isNull);
        await _until(tester, () => controller.call?.ended ?? false, seconds: 10);
        expect(controller.call!.transferredTo, '1003');
        expect(controller.history.first.result, CallResult.answered);
        debugPrint('LIBREVOICE-TRANSFERRED');
        await controller.logout();
        return;
      }

      if (!_answer) {
        await controller.reject();
        await _until(tester, () => controller.call?.ended ?? false, seconds: 10);
        expect(controller.history.first.result, CallResult.rejected);
        await controller.logout();
        return;
      }

      // Contestar: Telecom informa de las salidas de audio y se cambia al altavoz.
      await controller.answer();
      await _until(tester, () => controller.call?.connectedAt != null, seconds: 10);
      expect(controller.call!.connectedAt, isNotNull);
      await _until(tester, () => controller.audioRoutes.available.length >= 2, seconds: 5);
      debugPrint(
        'LIBREVOICE-ROUTES ${controller.audioRoutes.available} '
        'current=${controller.audioRoutes.current}',
      );
      expect(controller.audioRoutes.available, contains(AudioRoute.speaker));
      await controller.setAudioRoute(AudioRoute.speaker);
      await _until(tester, () => controller.audioRoutes.current == AudioRoute.speaker, seconds: 5);
      expect(controller.audioRoutes.current, AudioRoute.speaker);
      debugPrint('LIBREVOICE-SPEAKER');

      // El otro extremo cuelga (BYE de la centralita de prueba).
      await _until(tester, () => controller.call?.ended ?? false, seconds: 15);
      expect(controller.history.first.result, CallResult.answered);
      await controller.logout();
    },
    skip: _ca.isEmpty,
  );
}
