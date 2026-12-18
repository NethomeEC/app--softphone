import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../src/rust/api/softphone.dart' as sip;
import 'account_store.dart';
import 'platform_support.dart';

/// Estado de una llamada (v1: una sola a la vez).
class CallInfo {
  CallInfo({required this.id, required this.remote, required this.incoming});

  final int id;
  final String remote;
  final bool incoming;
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
  SoftphoneController({AccountStore? store}) : store = store ?? AccountStore();

  final AccountStore store;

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
          extension_: settings.extension,
          password: settings.secret,
          displayName: settings.displayName,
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
      call = CallInfo(id: id, remote: destination, incoming: false);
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
  Future<void> reject() => _onCall((c) => sip.rejectCall(callId: c.id));
  Future<void> hangup() => _onCall((c) => sip.hangupCall(callId: c.id));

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
      case sip.SipEvent_IncomingCall(:final callId, :final remote):
        if (call != null && !call!.ended) {
          sip.rejectCall(callId: callId); // v1: una llamada a la vez
          return;
        }
        call = CallInfo(id: callId, remote: _prettyRemote(remote), incoming: true)
          ..status = sip.CallStatus.incoming;
      case sip.SipEvent_CallState(:final callId, :final state, :final code, :final reason):
        final c = call;
        if (c == null || c.id != callId) return;
        c.status = state;
        if (state == sip.CallStatus.confirmed) c.connectedAt ??= DateTime.now();
        if (state == sip.CallStatus.disconnected) c.endReason = '$code $reason'.trim();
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
      401 || 403 => 'Extensión o secret incorrectos ($code)',
      404 => 'Extensión no encontrada (404)',
      408 => 'El servidor no responde (408)',
      0 => reason.isEmpty ? 'Error de conexión' : reason,
      _ => '$code $reason'.trim(),
    };
  }

  /// `"Ana" <sip:1002@pbx>` → `Ana (1002)`.
  static String _prettyRemote(String remote) {
    final m = RegExp(r'^\s*"?([^"<]*?)"?\s*<sips?:([^@>]+)').firstMatch(remote);
    if (m == null) return remote;
    final name = m.group(1)!.trim();
    final user = m.group(2)!;
    return name.isEmpty ? user : '$name ($user)';
  }

  @override
  void dispose() {
    _events?.cancel();
    sip.stopEngine();
    super.dispose();
  }
}
