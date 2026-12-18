import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nethome_softphone/core/softphone_controller.dart';
import 'package:nethome_softphone/main.dart';
import 'package:nethome_softphone/src/rust/api/softphone.dart' as sip;
import 'package:nethome_softphone/src/rust/frb_generated.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await RustLib.init());

  testWidgets('arranca el motor SIP y muestra la pantalla principal', (tester) async {
    final controller = SoftphoneController();
    await tester.pumpWidget(SoftphoneApp(controller: controller));
    await controller.start();
    await tester.pumpAndSettle();

    expect(controller.engineError, isNull);
    expect(find.text('Nethome Softphone'), findsOneWidget);
    // El motor responde: hay al menos un dispositivo de audio.
    expect(await sip.audioDevices(), isNotEmpty);
  });
}
