import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

/// Pide permiso de micrófono donde el sistema lo exige en tiempo de ejecución.
/// Si ya está concedido no muestra nada (importante al contestar desde segundo plano).
/// En escritorio devuelve `true`: macOS lo pide sólo al abrir el dispositivo.
Future<bool> ensureMicrophonePermission() async {
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return true;
  if (await Permission.microphone.isGranted) return true;
  return (await Permission.microphone.request()).isGranted;
}

/// Android 13+: las notificaciones (llamada entrante, servicio en segundo plano) necesitan
/// permiso. En el resto de plataformas no hace nada.
Future<bool> ensureNotificationPermission() async {
  if (kIsWeb || !Platform.isAndroid) return true;
  if (await Permission.notification.isGranted) return true;
  return (await Permission.notification.request()).isGranted;
}
