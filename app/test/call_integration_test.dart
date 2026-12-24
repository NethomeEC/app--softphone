import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:librevoice/core/call_integration.dart';

class _Listener implements SystemCallListener {
  final events = <String>[];

  @override
  void onSystemAnswer(int callId) => events.add('answer $callId');
  @override
  void onSystemEnd(int callId) => events.add('end $callId');
  @override
  void onSystemHold(int callId, bool hold) => events.add('hold $callId $hold');
  @override
  void onSystemMute(int callId, bool mute) => events.add('mute $callId $mute');
  @override
  void onSystemDtmf(int callId, String digits) => events.add('dtmf $callId $digits');
  @override
  void onAudioRoutes(AudioRouteState state) => events.add('routes');
  @override
  void onAudioActivated() => events.add('audio');
  @override
  void onNetworkChanged(List<String> dnsServers) => events.add('network $dnsServers');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('librevoice/system');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> fromSystem(String method, int callId) => messenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(MethodCall(method, {'callId': callId})),
    (_) {},
  );

  test('avisa de la entrante y de su final en todas las plataformas de escritorio', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'init' ? {'dnsServers': <String>[]} : null;
    });
    final integration = CallIntegration();
    expect(integration.supported, isTrue);
    await integration.init(_Listener());
    await integration.reportIncoming(7, '0991234567', 'Ana', labels: {'title': 'Llamada entrante'});
    await integration.reportEnded(7, 'missed');

    expect(calls.map((c) => c.method), ['init', 'reportIncoming', 'reportEnded']);
    expect(calls[1].arguments, {
      'callId': 7,
      'number': '0991234567',
      'name': 'Ana',
      'labels': {'title': 'Llamada entrante'},
      'dark': false,
    });
    expect(calls[2].arguments, {'callId': 7, 'reason': 'missed'});
  });

  test('contestar y rechazar desde el aviso llegan a la app', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    final listener = _Listener();
    await CallIntegration().init(listener);
    await fromSystem('answer', 7);
    await fromSystem('end', 8);
    expect(listener.events, ['answer 7', 'end 8']);
  });

  test('sin la parte nativa (o sin un método) no falla', () async {
    final integration = CallIntegration();
    await integration.init(_Listener());
    await integration.reportIncoming(1, '100', null);
    await integration.setBackgroundMode(true);
    expect(await integration.takePendingAnswer(), isNull);
  });
}
