import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

/// Copia el bundle de CAs empaquetado a un fichero real (OpenSSL necesita una ruta)
/// y devuelve su ruta. Se reescribe en cada arranque para recoger actualizaciones.
Future<String> installCaBundle() async {
  final data = await rootBundle.load('assets/certs/cacert.pem');
  final dir = await getApplicationSupportDirectory();
  final file = File('${dir.path}/cacert.pem');
  await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
  return file.path;
}

/// Pide permiso de micrófono donde el sistema lo exige en tiempo de ejecución.
/// En escritorio devuelve `true`: macOS lo pide solo al abrir el dispositivo.
Future<bool> ensureMicrophonePermission() async {
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return true;
  final status = await Permission.microphone.request();
  return status.isGranted;
}
