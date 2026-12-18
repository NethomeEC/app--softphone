import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

enum CallDirection { incoming, outgoing }

enum CallResult {
  /// Se habló (la llamada llegó a conectarse).
  answered,

  /// Entrante que nadie contestó.
  missed,

  /// Entrante rechazada en este dispositivo.
  rejected,

  /// Saliente cancelada antes de que contestaran.
  cancelled,

  /// Saliente que falló o no fue contestada (ocupado, no disponible, error…).
  failed,
}

/// Una entrada del historial local de llamadas.
class CallRecord {
  const CallRecord({
    required this.number,
    this.name,
    required this.direction,
    required this.result,
    required this.startedAt,
    this.duration = Duration.zero,
    this.secure = false,
    this.reason,
    this.accountId,
  });

  /// Lo que se puede volver a marcar (usuario del URI o número).
  final String number;
  final String? name;
  final CallDirection direction;
  final CallResult result;
  final DateTime startedAt;

  /// Tiempo hablado (cero si no se conectó).
  final Duration duration;

  /// El audio fue cifrado con SRTP.
  final bool secure;

  /// Código y razón SIP del final, si no fue una llamada normal.
  final String? reason;

  /// Cuenta (id local) por la que entró o salió: devolver la llamada usa la misma.
  final String? accountId;

  String get displayName => (name?.isNotEmpty ?? false) ? name! : number;

  Map<String, Object?> toJson() => {
    'number': number,
    if (name != null) 'name': name,
    'direction': direction.name,
    'result': result.name,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'durationMs': duration.inMilliseconds,
    'secure': secure,
    if (reason != null) 'reason': reason,
    if (accountId != null) 'account': accountId,
  };

  static CallRecord? fromJson(Object? json) {
    if (json is! Map) return null;
    final direction = CallDirection.values.asNameMap()[json['direction']];
    final result = CallResult.values.asNameMap()[json['result']];
    final startedAt = DateTime.tryParse(json['startedAt'] as String? ?? '');
    final number = json['number'];
    if (direction == null || result == null || startedAt == null || number is! String) {
      return null;
    }
    return CallRecord(
      number: number,
      name: json['name'] as String?,
      direction: direction,
      result: result,
      startedAt: startedAt.toLocal(),
      duration: Duration(milliseconds: (json['durationMs'] as num?)?.toInt() ?? 0),
      secure: json['secure'] == true,
      reason: json['reason'] as String?,
      accountId: json['account'] as String?,
    );
  }

  /// Clasifica cómo terminó una llamada.
  static CallResult classify({
    required bool incoming,
    required bool connected,
    required bool endedLocally,
    required int code,
  }) {
    if (connected) return CallResult.answered;
    if (incoming) return endedLocally ? CallResult.rejected : CallResult.missed;
    return endedLocally || code == 487 ? CallResult.cancelled : CallResult.failed;
  }
}

/// Historial guardado en un JSON local (nunca sale del dispositivo). Más reciente primero.
class CallHistoryStore {
  CallHistoryStore({Directory? directory})
    : _directory = directory; // ignore: prefer_initializing_formals

  static const maxEntries = 500;
  Directory? _directory;

  Future<File> _file() async {
    _directory ??= await getApplicationSupportDirectory();
    return File('${_directory!.path}/call_history.json');
  }

  Future<List<CallRecord>> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return [];
      final data = jsonDecode(await file.readAsString());
      if (data is! List) return [];
      return data.map(CallRecord.fromJson).whereType<CallRecord>().toList();
    } on FormatException {
      return []; // fichero corrupto: se empieza de cero
    }
  }

  Future<void> save(List<CallRecord> records) async {
    final file = await _file();
    final kept = records.take(maxEntries).map((r) => r.toJson()).toList();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(kept), flush: true);
    await tmp.rename(file.path);
  }
}
