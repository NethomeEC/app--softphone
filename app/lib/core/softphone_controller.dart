import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../src/rust/api/softphone.dart' as sip;
import 'account_store.dart';
import 'call_history.dart';
import 'platform_support.dart';

/// Estado de una llamada (una sola a la vez por ahora).
class CallInfo {
  CallInfo({required this.id, required this.number, this.name, required this.incoming});

  final int id;

  /// Número / usuario remoto (se puede volver a marcar).
  final String number;

  /// Nombre visible del otro extremo, si lo envió.
  final String? name;
  final bool incoming;
  final DateTime startedAt = DateTime.now();

  /// Colgada o rechazada desde este dispositivo.
  bool endedLocally = false;

  String get remote => (name?.isNotEmpty ?? false) ? '$name ($number)' : number;
  sip.CallStatus status = sip.CallStatus.calling;
  sip.MediaStatus media = sip.MediaStatus.none;
  bool secure = false;
  bool muted = false;
  bool held = false;
  DateTime? connectedAt;
  String? endReason;

  bool get ended => status == sip.CallStatus.disconnected;
}

enum RegistrationView { none, registering, registered, failed }

/// Único punto de contacto de la UI con el motor SIP.
class SoftphoneController extends ChangeNotifier {
  SoftphoneController({AccountStore? store, CallHistoryStore? history})
    : store = store ?? AccountStore(),
      historyStore = history ?? CallHistoryStore();

  final AccountStore store;
  final CallHistoryStore historyStore;

  /// Historial local, más reciente primero.
  List<CallRecord> history = [];

  /// Perdidas desde la última vez que se abrió el historial.
  int unseenMissed = 0;

  static const _maxLogLines = 2000;
  final _logs = ListQueue<String>();
  StreamSubscription<sip.SipEvent>? _events;

  AccountSettings? account;
  RegistrationView registration = RegistrationView.none;
  String registrationDetail = '';
  String? tlsError;
  String? engineError;
  CallInfo? call;

  List<String> get logs => List.unmodifiable(_logs);

  /// Arranca el motor y, si hay cuenta guardada, se registra.
  Future<void> start() async {
    final String caFile;
    try {
      caFile = await installCaBundle();
    } catch (e) {
      engineError = 'No se pudo preparar el bundle de certificados: $e';
      notifyListeners();
      return;
    }
    _events = sip
        .startEngine(logLevel: 4, caFile: caFile)
        .listen(
          _onEvent,
          onError: (Object e) {
            engineError = e.toString();
            notifyListeners();
          },
        );
    try {
      history = await historyStore.load();
    } catch (e) {
      _log('ERROR no se pudo leer el historial: $e');
    }
    notifyListeners();
    final saved = await store.load();
    if (saved != null) await connect(saved, persist: false);
  }

  Future<void> connect(AccountSettings settings, {bool persist = true}) async {
    if (persist) await store.save(settings);
    account = settings;
    registration = RegistrationView.registering;
    registrationDetail = '';
    tlsError = null;
    notifyListeners();
    try {
      await sip.registerAccount(
        account: sip.SipAccount(
          host: settings.host,
          port: settings.port,
          transport: settings.transport,
          extension_: settings.extension,
          authUser: settings.authUser,
          password: settings.secret,
          displayName: settings.displayName,
          outboundProxy: settings.outboundProxy,
          srtp: settings.srtp,
          stunServer: settings.stunServer,
        ),
      );
    } catch (e) {
      registration = RegistrationView.failed;
      registrationDetail = _errorText(e);
      notifyListeners();
    }
  }

  /// Des-registra y olvida el secret guardado.
  Future<void> logout() async {
    await _guard(() => sip.removeAccount());
    await store.clearSecret();
    account = null;
    registration = RegistrationView.none;
    registrationDetail = '';
    notifyListeners();
  }

  Future<void> refreshRegistration() => _guard(() => sip.refreshRegistration());

  Future<String?> dial(String destination) async {
    if (call != null && !call!.ended) return 'Ya hay una llamada en curso';
    if (!await ensureMicrophonePermission()) return 'Se necesita permiso de micrófono para llamar';
    try {
      final id = await sip.makeCall(destination: destination);
      call = CallInfo(id: id, number: destination.trim(), incoming: false);
      notifyListeners();
      return null;
    } catch (e) {
      return _errorText(e);
    }
  }

  Future<void> answer() => _onCall((c) async {
    if (!await ensureMicrophonePermission()) {
      _log('ERROR sin permiso de micrófono: se rechaza la llamada');
      await sip.rejectCall(callId: c.id);
      return;
    }
    await sip.answerCall(callId: c.id);
  });
  Future<void> reject() => _onCall((c) {
    c.endedLocally = true;
    return sip.rejectCall(callId: c.id);
  });
  Future<void> hangup() => _onCall((c) {
    c.endedLocally = true;
    return sip.hangupCall(callId: c.id);
  });

  /// El usuario abrió el historial: ya vio las perdidas.
  void markMissedSeen() {
    if (unseenMissed == 0) return;
    unseenMissed = 0;
    notifyListeners();
  }

  Future<void> deleteHistoryEntry(CallRecord record) async {
    history = [...history]..remove(record);
    notifyListeners();
    await _saveHistory();
  }

  Future<void> clearHistory() async {
    history = [];
    unseenMissed = 0;
    notifyListeners();
    await _saveHistory();
  }

  void _record(CallInfo c, int code, String reason) {
    final result = CallRecord.classify(
      incoming: c.incoming,
      connected: c.connectedAt != null,
      endedLocally: c.endedLocally,
      code: code,
    );
    final normal = result == CallResult.answered || result == CallResult.cancelled;
    final entry = CallRecord(
      number: c.number,
      name: c.name,
      direction: c.incoming ? CallDirection.incoming : CallDirection.outgoing,
      result: result,
      startedAt: c.startedAt,
      duration: c.connectedAt == null ? Duration.zero : DateTime.now().difference(c.connectedAt!),
      secure: c.secure,
      reason: normal ? null : '$code $reason'.trim(),
    );
    history = [entry, ...history].take(CallHistoryStore.maxEntries).toList();
    if (result == CallResult.missed) unseenMissed++;
    _saveHistory();
  }

  Future<void> _saveHistory() => _guard(() => historyStore.save(history));

  Future<void> toggleMute() => _onCall((c) async {
    await sip.setMute(callId: c.id, mute: !c.muted);
    c.muted = !c.muted;
  });

  Future<void> toggleHold() => _onCall((c) async {
    await sip.setHold(callId: c.id, hold: !c.held);
    c.held = !c.held;
  });

  Future<void> dtmf(String digits) => _onCall((c) => sip.sendDtmf(callId: c.id, digits: digits));

  /// Cierra la pantalla de una llamada terminada.
  void dismissCall() {
    if (call?.ended ?? false) {
      call = null;
      notifyListeners();
    }
  }

  void _onEvent(sip.SipEvent ev) {
    switch (ev) {
      case sip.SipEvent_Log(:final level, :final message):
        _log('[$level] $message');
        return; // sin notifyListeners: la pantalla de logs refresca por su cuenta
      case sip.SipEvent_Registration(:final state, :final code, :final reason):
        switch (state) {
          case sip.RegState.registered:
            registration = RegistrationView.registered;
            registrationDetail = '';
          case sip.RegState.unregistered:
            registration = RegistrationView.none;
            registrationDetail = '';
          case sip.RegState.failed:
            registration = RegistrationView.failed;
            registrationDetail = _regFailure(code, reason);
        }
      case sip.SipEvent_Transport(:final connected, :final host, :final tlsError):
        _log('TLS ${connected ? 'conectado' : 'desconectado'} $host ${tlsError ?? ''}');
        this.tlsError = tlsError;
      case sip.SipEvent_IncomingCall(:final callId, :final remote, :final remoteName):
        if (call != null && !call!.ended) {
          sip.rejectCall(callId: callId); // una llamada a la vez
          return;
        }
        final (number, uriName) = parseRemote(remote);
        final name = remoteName.trim().isNotEmpty ? remoteName.trim() : uriName;
        call = CallInfo(id: callId, number: number, name: name, incoming: true)
          ..status = sip.CallStatus.incoming;
      case sip.SipEvent_CallState(:final callId, :final state, :final code, :final reason):
        final c = call;
        if (c == null || c.id != callId) return;
        c.status = state;
        if (state == sip.CallStatus.confirmed) c.connectedAt ??= DateTime.now();
        if (state == sip.CallStatus.disconnected) {
          c.endReason = '$code $reason'.trim();
          _record(c, code, reason);
        }
      case sip.SipEvent_CallMedia(:final callId, :final state, :final secure):
        final c = call;
        if (c == null || c.id != callId) return;
        c.media = state;
        c.secure = secure;
    }
    notifyListeners();
  }

  void _log(String line) {
    _logs.addLast('${DateTime.now().toIso8601String().substring(11, 23)} $line');
    while (_logs.length > _maxLogLines) {
      _logs.removeFirst();
    }
  }

  Future<void> _onCall(Future<void> Function(CallInfo c) action) async {
    final c = call;
    if (c == null || c.ended) return;
    await _guard(() => action(c));
    notifyListeners();
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      _log('ERROR ${_errorText(e)}');
    }
  }

  static String _errorText(Object e) {
    final s = e.toString();
    return s.startsWith('AnyhowException(') ? s.substring(16, s.length - 1) : s;
  }

  static String _regFailure(int code, String reason) {
    return switch (code) {
      401 || 403 => 'Usuario o contraseña incorrectos ($code)',
      404 => 'Usuario no encontrado (404)',
      408 => 'El servidor no responde (408)',
      0 => reason.isEmpty ? 'Error de conexión' : reason,
      _ => '$code $reason'.trim(),
    };
  }

  /// `"Ana" <sip:1002@pbx>` o `sip:1002@pbx;x=y` → (`1002`, `Ana` o null).
  static (String number, String? name) parseRemote(String remote) {
    final m = RegExp(r'^\s*(?:"?([^"<]*?)"?\s*<)?\s*sips?:([^@>;]+)').firstMatch(remote);
    if (m == null) return (remote.trim(), null);
    final name = m.group(1)?.trim();
    return (m.group(2)!, (name?.isEmpty ?? true) ? null : name);
  }

  @override
  void dispose() {
    _events?.cancel();
    sip.stopEngine();
    super.dispose();
  }
}
