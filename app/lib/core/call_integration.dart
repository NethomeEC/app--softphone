import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Salidas de audio de una llamada en móvil.
enum AudioRoute { earpiece, speaker, bluetooth, headset }

class AudioRouteState {
  const AudioRouteState({this.current, this.available = const {}, this.bluetoothName});

  final AudioRoute? current;
  final Set<AudioRoute> available;

  /// Nombre del dispositivo Bluetooth activo o disponible, si el sistema lo da.
  final String? bluetoothName;

  /// Hay más de dos opciones (p. ej. Bluetooth): mostrar un selector en vez de un botón.
  bool get needsPicker => available.length > 2;

  static AudioRouteState fromMap(Map<Object?, Object?> m) {
    AudioRoute? parse(Object? v) => AudioRoute.values.asNameMap()[v];
    return AudioRouteState(
      current: parse(m['current']),
      available: {for (final v in (m['available'] as List? ?? const [])) ?parse(v)},
      bluetoothName: m['bluetoothName'] as String?,
    );
  }
}

/// Acciones que el sistema (pantalla de llamada, Bluetooth, coche, reloj…) pide a la app.
abstract interface class SystemCallListener {
  void onSystemAnswer(int callId);
  void onSystemEnd(int callId);
  void onSystemHold(int callId, bool hold);
  void onSystemMute(int callId, bool mute);
  void onSystemDtmf(int callId, String digits);
  void onAudioRoutes(AudioRouteState state);

  /// iOS: CallKit activó la sesión de audio; hay que (re)abrir los dispositivos.
  void onAudioActivated();

  /// La red cambió. [dnsServers]: servidores DNS de la nueva red (Android) o vacío.
  void onNetworkChanged(List<String> dnsServers);
}

/// Puente con la integración nativa de llamadas: ConnectionService (Android), CallKit (iOS)
/// y, en escritorio, el aviso de llamada entrante cuando la app no está en primer plano:
/// - macOS: tarjeta con Contestar/Rechazar encima de todo (en cualquier escritorio y sobre una app
///   a pantalla completa), rebote en el Dock y notificación;
/// - Windows: ventana encima de las demás y botón de la barra de tareas parpadeando;
/// - Linux: la misma tarjeta que en macOS; sin servidor X (ni XWayland), notificación con
///   Contestar/Rechazar.
///
/// Ninguno quita el teclado a la app en uso, y todo vuelve a su sitio al contestar o terminar.
class CallIntegration {
  CallIntegration({MethodChannel? channel, bool? supported})
    : _channel = channel ?? const MethodChannel('librevoice/system'),
      supported = supported ?? !kIsWeb;

  final MethodChannel _channel;
  final bool supported;
  SystemCallListener? _listener;

  /// Servidores DNS del sistema que el motor no detecta por sí mismo (Android).
  List<String> dnsServers = const [];

  Future<void> init(SystemCallListener listener) async {
    _listener = listener;
    if (!supported) return;
    _channel.setMethodCallHandler(_onCall);
    final info = await _invoke<Map<Object?, Object?>>('init');
    dnsServers = _strings(info?['dnsServers']);
  }

  static List<String> _strings(Object? v) => [for (final s in (v as List? ?? const [])) '$s'];

  Future<dynamic> _onCall(MethodCall call) async {
    final l = _listener;
    if (l == null) return null;
    final args = (call.arguments as Map?) ?? const {};
    final id = (args['callId'] as num?)?.toInt() ?? -1;
    switch (call.method) {
      case 'answer':
        l.onSystemAnswer(id);
      case 'end':
        l.onSystemEnd(id);
      case 'hold':
        l.onSystemHold(id, args['hold'] == true);
      case 'mute':
        l.onSystemMute(id, args['mute'] == true);
      case 'dtmf':
        l.onSystemDtmf(id, args['digits'] as String? ?? '');
      case 'audioRoutes':
        l.onAudioRoutes(AudioRouteState.fromMap(args));
      case 'audioActivated':
        l.onAudioActivated();
      case 'networkChanged':
        dnsServers = _strings(args['dnsServers']);
        l.onNetworkChanged(dnsServers);
    }
    return null;
  }

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('librevoice/system $method: ${e.code} ${e.message}');
      return null;
    }
  }

  /// Llamada entrante: el sistema muestra su pantalla y hace sonar el timbre (móvil) o un aviso
  /// (escritorio). [labels]: textos traducidos para el aviso (`title`, `answer`, `decline`);
  /// [dark]: la app está en su tema oscuro.
  Future<void> reportIncoming(
    int callId,
    String number,
    String? name, {
    Map<String, String> labels = const {},
    bool dark = false,
  }) => _invoke('reportIncoming', {
    'callId': callId,
    'number': number,
    'name': name,
    'labels': labels,
    'dark': dark,
  });

  /// Llamada saliente ya iniciada en el motor SIP.
  Future<void> reportOutgoing(int callId, String number) =>
      _invoke('reportOutgoing', {'callId': callId, 'number': number});

  Future<void> reportConnected(int callId) => _invoke('reportConnected', {'callId': callId});

  /// `reason`: `local` (colgó este dispositivo), `remote`, `rejected`, `missed` o `failed`.
  Future<void> reportEnded(int callId, String reason) =>
      _invoke('reportEnded', {'callId': callId, 'reason': reason});

  Future<void> reportHold(int callId, bool hold) =>
      _invoke('reportHold', {'callId': callId, 'hold': hold});

  Future<void> reportMuted(int callId, bool mute) =>
      _invoke('reportMuted', {'callId': callId, 'mute': mute});

  Future<void> setAudioRoute(AudioRoute route) => _invoke('setAudioRoute', {'route': route.name});

  /// Android: servicio en primer plano que mantiene el registro con la app cerrada.
  Future<void> setBackgroundMode(bool enabled) =>
      _invoke('setBackgroundMode', {'enabled': enabled});

  /// Android: la app se abrió desde la notificación de llamada entrante para contestar.
  Future<int?> takePendingAnswer() => _invoke<int>('takePendingAnswer');
}
