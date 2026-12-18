import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';

import '../l10n/gen/app_localizations.dart';
import '../src/rust/api/softphone.dart' as sip;
import 'account_store.dart';
import 'app_settings.dart';
import 'call_history.dart';
import 'call_integration.dart';
import 'certificates.dart';
import 'contacts.dart';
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

  /// Código y razón SIP del final (vacío si fue normal).
  int endCode = 0;
  String endReason = '';

  /// Transferencia ciega en curso (destino), la que terminó la llamada, o el motivo del último
  /// intento fallido.
  String? transferringTo;
  String? transferredTo;
  String? transferError;

  bool get ended => status == sip.CallStatus.disconnected;
  bool get ringing =>
      incoming && (status == sip.CallStatus.incoming || status == sip.CallStatus.early);
}

enum RegistrationView { none, registering, registered, failed }

/// Por qué no se pudo iniciar una llamada (la UI lo traduce).
sealed class DialError {
  const DialError();
}

class DialBusy extends DialError {
  const DialBusy();
}

class DialNoMicrophone extends DialError {
  const DialNoMicrophone();
}

class DialFailed extends DialError {
  const DialFailed(this.detail);
  final String detail;
}

/// Único punto de contacto de la UI con el motor SIP y con la integración del sistema.
class SoftphoneController extends ChangeNotifier implements SystemCallListener {
  SoftphoneController({
    AccountStore? store,
    CallHistoryStore? history,
    CertificateStore? certificates,
    CallIntegration? integration,
    AppSettings? settings,
    ContactBook? contacts,
  }) : store = store ?? AccountStore(),
       historyStore = history ?? CallHistoryStore(),
       certificateStore = certificates ?? CertificateStore(),
       integration = integration ?? CallIntegration(),
       settings = settings ?? AppSettings(),
       contacts = contacts ?? ContactBook();

  final AccountStore store;
  final CallHistoryStore historyStore;
  final CertificateStore certificateStore;
  final CallIntegration integration;
  final AppSettings settings;

  /// Agenda propia y del sistema; da nombre a los números en llamadas e historial.
  final ContactBook contacts;

  /// Historial local, más reciente primero.
  List<CallRecord> history = [];

  /// Perdidas desde la última vez que se abrió el historial.
  int unseenMissed = 0;

  /// CAs importadas por el usuario (además de las públicas).
  List<TrustedCertificate> trustedCertificates = [];

  static const _maxLogLines = 2000;
  final _logs = ListQueue<String>();
  StreamSubscription<sip.SipEvent>? _events;
  bool _engineRunning = false;

  AccountSettings? account;
  RegistrationView registration = RegistrationView.none;

  /// Último fallo de registro: código SIP (0 = error de red/transporte) y razón.
  int registrationCode = 0;
  String registrationReason = '';

  /// Error de verificación TLS del certificado del servidor, si lo hubo.
  String? tlsError;
  String? engineError;
  CallInfo? call;

  /// Ruta de audio de la llamada en móvil (altavoz, Bluetooth…).
  AudioRouteState audioRoutes = const AudioRouteState();

  List<String> get logs => List.unmodifiable(_logs);

  /// Arranca el motor y, si hay cuenta guardada, se registra.
  Future<void> start() async {
    await settings.load();
    try {
      trustedCertificates = await certificateStore.load();
    } catch (e) {
      _log('ERROR trusted CAs: $e');
    }
    try {
      history = await historyStore.load();
    } catch (e) {
      _log('ERROR call history: $e');
    }
    await contacts.load();
    await integration.init(this);
    if (!await _startEngine()) return;
    if (settings.inputDevice != null || settings.outputDevice != null) {
      await _applyAudioDevices();
    }
    final saved = await store.load();
    if (saved != null) await connect(saved, persist: false);
    // Android: la app se abrió pulsando "Contestar" en la notificación.
    final pending = await integration.takePendingAnswer();
    if (pending != null) onSystemAnswer(pending);
  }

  Future<bool> _startEngine() async {
    final String caFile;
    try {
      caFile = await certificateStore.writeBundle(trustedCertificates);
    } catch (e) {
      engineError = 'CA bundle: $e';
      notifyListeners();
      return false;
    }
    engineError = null;
    _events = sip
        .startEngine(logLevel: kDebugMode ? 5 : 4, caFile: caFile)
        .listen(
          _onEvent,
          onError: (Object e) {
            engineError = _errorText(e);
            _engineRunning = false;
            notifyListeners();
          },
        );
    _engineRunning = true;
    if (integration.dnsServers.isNotEmpty) {
      await _guard(() => sip.setDnsServers(servers: integration.dnsServers));
    }
    notifyListeners();
    return true;
  }

  /// Reinicia el motor (p. ej. al quitar una CA) y vuelve a registrar la cuenta.
  Future<void> _restartEngine() async {
    if (call != null && !call!.ended) return; // nunca en mitad de una llamada
    await _events?.cancel();
    sip.stopEngine();
    _engineRunning = false;
    if (!await _startEngine()) return;
    final a = account;
    if (a != null) await connect(a, persist: false);
  }

  Future<void> connect(AccountSettings settings, {bool persist = true}) async {
    if (persist) await store.save(settings);
    account = settings;
    registration = RegistrationView.registering;
    registrationCode = 0;
    registrationReason = '';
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
      await _updateBackground();
    } catch (e) {
      registration = RegistrationView.failed;
      registrationCode = 0;
      registrationReason = _errorText(e);
      notifyListeners();
    }
  }

  /// Des-registra y olvida la contraseña guardada.
  Future<void> logout() async {
    await _guard(() => sip.removeAccount());
    await store.clearSecret();
    account = null;
    registration = RegistrationView.none;
    registrationCode = 0;
    registrationReason = '';
    await _updateBackground();
    notifyListeners();
  }

  Future<void> refreshRegistration() => _guard(() => sip.refreshRegistration());

  Future<void> setBackground(bool enabled) async {
    await settings.setBackground(enabled);
    if (enabled) await ensureNotificationPermission();
    await _updateBackground();
    notifyListeners();
  }

  Future<void> _updateBackground() =>
      integration.setBackgroundMode(settings.background && account != null);

  // ---------- certificados ----------

  /// Importa CAs de un archivo. Devuelve cuántas son nuevas.
  Future<int> importCertificates(Uint8List bytes) async {
    final parsed = TrustedCertificate.parse(bytes); // FormatException si no hay ninguna
    final known = trustedCertificates.map((c) => c.sha256).toSet();
    final added = [
      for (final c in parsed)
        if (known.add(c.sha256)) c,
    ];
    if (added.isEmpty) return 0;
    trustedCertificates = [...trustedCertificates, ...added];
    await certificateStore.save(trustedCertificates);
    // Sin reiniciar: se añaden al contexto TLS y se reintenta el registro.
    if (_engineRunning) {
      for (final c in added) {
        await _guard(() => sip.addTrustedCa(pem: c.pem));
      }
      await certificateStore.writeBundle(trustedCertificates);
      if (account != null) {
        tlsError = null;
        await refreshRegistration();
      }
    }
    notifyListeners();
    return added.length;
  }

  Future<void> removeCertificate(TrustedCertificate cert) async {
    trustedCertificates = [...trustedCertificates]..removeWhere((c) => c.sha256 == cert.sha256);
    await certificateStore.save(trustedCertificates);
    notifyListeners();
    await _restartEngine(); // OpenSSL no permite quitar una CA en caliente
  }

  // ---------- llamadas ----------

  Future<DialError?> dial(String destination) async {
    if (call != null && !call!.ended) return const DialBusy();
    if (!await ensureMicrophonePermission()) return const DialNoMicrophone();
    try {
      final number = destination.trim();
      final id = await sip.makeCall(destination: number);
      call = CallInfo(id: id, number: number, name: contacts.lookup(number)?.name, incoming: false);
      audioRoutes = const AudioRouteState();
      notifyListeners();
      unawaited(integration.reportOutgoing(id, number));
      return null;
    } catch (e) {
      return DialFailed(_errorText(e));
    }
  }

  Future<void> answer() => _onCall((c) async {
    if (!c.ringing) return;
    await _stopRinging(); // libera la salida de audio antes de abrir la de la llamada
    if (!await ensureMicrophonePermission()) {
      _log('ERROR microphone permission denied: rejecting call');
      c.endedLocally = true;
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

  Future<void> toggleMute() => _setMute(!(call?.muted ?? false), report: true);

  Future<void> _setMute(bool mute, {required bool report}) => _onCall((c) async {
    await sip.setMute(callId: c.id, mute: mute);
    c.muted = mute;
    if (report) unawaited(integration.reportMuted(c.id, mute));
  });

  Future<void> toggleHold() => _setHold(!(call?.held ?? false), report: true);

  Future<void> _setHold(bool hold, {required bool report}) => _onCall((c) async {
    await sip.setHold(callId: c.id, hold: hold);
    c.held = hold;
    if (report) unawaited(integration.reportHold(c.id, hold));
  });

  /// Transferencia ciega a [destination]. Devuelve el error si no se pudo pedir (destino no
  /// válido, sin llamada…); el resultado llega después (la llamada termina o `transferError`).
  Future<String?> transfer(String destination) async {
    final c = call;
    final number = destination.trim();
    if (c == null || c.ended || c.status != sip.CallStatus.confirmed || number.isEmpty) {
      return null;
    }
    try {
      c.transferError = null;
      c.transferringTo = number;
      notifyListeners();
      await sip.transferCall(callId: c.id, destination: number);
      return null;
    } catch (e) {
      c.transferringTo = null;
      notifyListeners();
      return _errorText(e);
    }
  }

  Future<void> dtmf(String digits) => _onCall((c) => sip.sendDtmf(callId: c.id, digits: digits));

  Future<void> setAudioRoute(AudioRoute route) => integration.setAudioRoute(route);

  /// Escritorio: dispositivos elegidos por nombre (null = los del sistema).
  String? get captureDevice => settings.inputDevice;
  set captureDevice(String? name) => settings.inputDevice = name;
  String? get playbackDevice => settings.outputDevice;
  set playbackDevice(String? name) => settings.outputDevice = name;

  Future<void> setAudioDevices(String? input, String? output) async {
    await settings.setAudioDevices(input, output);
    await _applyAudioDevices();
  }

  Future<void> _applyAudioDevices() => _guard(() async {
    final input = settings.inputDevice, output = settings.outputDevice;
    if (input == null && output == null) {
      await sip.setAudioDevices(capture: -1, playback: -1);
      return;
    }
    final devices = await sip.audioDevices();
    int find(String? name, bool isInput) => devices
        .where((d) => d.name == name && (isInput ? d.inputs > 0 : d.outputs > 0))
        .map((d) => d.index)
        .firstWhere((_) => true, orElse: () => -1);
    await sip.setAudioDevices(capture: find(input, true), playback: find(output, false));
  });

  /// Alterna entre altavoz y el auricular (o el dispositivo Bluetooth si es el que había).
  Future<void> toggleSpeaker() {
    final speaker = audioRoutes.current == AudioRoute.speaker;
    if (!speaker) return setAudioRoute(AudioRoute.speaker);
    final a = audioRoutes.available;
    final back = a.contains(AudioRoute.bluetooth)
        ? AudioRoute.bluetooth
        : a.contains(AudioRoute.headset)
        ? AudioRoute.headset
        : AudioRoute.earpiece;
    return setAudioRoute(back);
  }

  /// Cierra la pantalla de una llamada terminada.
  void dismissCall() {
    if (call?.ended ?? false) {
      call = null;
      notifyListeners();
    }
  }

  // ---------- historial ----------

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

  CallResult _record(CallInfo c, int code, String reason) {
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
    return result;
  }

  Future<void> _saveHistory() => _guard(() => historyStore.save(history));

  // ---------- eventos del motor ----------

  void _onEvent(sip.SipEvent ev) {
    switch (ev) {
      case sip.SipEvent_Log(:final level, :final message):
        _log('[$level] $message');
        return; // sin notifyListeners: la pantalla de logs refresca por su cuenta
      case sip.SipEvent_Registration(:final state, :final code, :final reason):
        switch (state) {
          case sip.RegState.registered:
            registration = RegistrationView.registered;
            registrationCode = 0;
            registrationReason = '';
            tlsError = null;
          case sip.RegState.unregistered:
            registration = RegistrationView.none;
          case sip.RegState.failed:
            registration = RegistrationView.failed;
            registrationCode = code;
            registrationReason = reason;
        }
      case sip.SipEvent_Transport(:final tlsError):
        if (tlsError != null) {
          _log('TLS: $tlsError');
          this.tlsError = tlsError;
        }
      case sip.SipEvent_IncomingCall(:final callId, :final remote, :final remoteName):
        if (call != null && !call!.ended) {
          sip.rejectCall(callId: callId); // una llamada a la vez
          return;
        }
        final (number, uriName) = parseRemote(remote);
        final name =
            contacts.lookup(number)?.name ??
            (remoteName.trim().isNotEmpty ? remoteName.trim() : uriName);
        call = CallInfo(id: callId, number: number, name: name, incoming: true)
          ..status = sip.CallStatus.incoming;
        audioRoutes = const AudioRouteState();
        _startRinging();
        final l = _strings;
        unawaited(
          integration.reportIncoming(
            callId,
            number,
            name,
            labels: {'title': l.callIncoming, 'answer': l.actionAnswer, 'decline': l.actionReject},
          ),
        );
      case sip.SipEvent_CallState(:final callId, :final state, :final code, :final reason):
        final c = call;
        if (c == null || c.id != callId) return;
        c.status = state;
        if (!c.ringing) _stopRinging();
        if (state == sip.CallStatus.confirmed && c.connectedAt == null) {
          c.connectedAt = DateTime.now();
          unawaited(integration.reportConnected(callId));
        }
        if (state == sip.CallStatus.disconnected) {
          if (c.transferringTo != null) c.transferredTo = c.transferringTo;
          c.endCode = code;
          c.endReason = reason;
          final result = _record(c, code, reason);
          unawaited(
            integration.reportEnded(callId, switch (result) {
              CallResult.missed => 'missed',
              CallResult.rejected => 'rejected',
              CallResult.failed => 'failed',
              _ => c.endedLocally ? 'local' : 'remote',
            }),
          );
        }
      case sip.SipEvent_TransferFailed(:final callId, :final code, :final reason):
        final c = call;
        if (c == null || c.id != callId) return;
        _log('transfer failed: $code $reason');
        c.transferringTo = null;
        c.transferError = reason.isNotEmpty ? reason : '$code';
      case sip.SipEvent_CallMedia(:final callId, :final state, :final secure):
        final c = call;
        if (c == null || c.id != callId) return;
        c.media = state;
        c.secure = secure;
    }
    notifyListeners();
  }

  // ---------- timbre (escritorio; en móvil suena el sistema) ----------

  static final bool _ringsInApp = !kIsWeb && !(Platform.isAndroid || Platform.isIOS);
  bool _ringing = false;

  void _startRinging() {
    if (!_ringsInApp || _ringing) return;
    _ringing = true;
    unawaited(_guard(sip.ringStart));
  }

  Future<void> _stopRinging() async {
    if (!_ringing) return;
    _ringing = false;
    await _guard(sip.ringStop);
  }

  /// Textos en el idioma de la app, para avisos que se muestran fuera de la interfaz.
  AppLocalizations get _strings {
    final wanted = settings.locale ?? PlatformDispatcher.instance.locale;
    final code = AppLocalizations.supportedLocales.any((l) => l.languageCode == wanted.languageCode)
        ? wanted.languageCode
        : 'en';
    return lookupAppLocalizations(Locale(code));
  }

  // ---------- acciones del sistema (CallKit / ConnectionService / notificaciones) ----------

  bool _isCurrent(int callId) => call != null && call!.id == callId && !call!.ended;

  @override
  void onSystemAnswer(int callId) {
    if (_isCurrent(callId)) answer();
  }

  @override
  void onSystemEnd(int callId) {
    if (!_isCurrent(callId)) return;
    if (call!.ringing) {
      reject();
    } else {
      hangup();
    }
  }

  @override
  void onSystemHold(int callId, bool hold) {
    if (_isCurrent(callId) && call!.held != hold) _setHold(hold, report: false);
  }

  @override
  void onSystemMute(int callId, bool mute) {
    if (_isCurrent(callId) && call!.muted != mute) _setMute(mute, report: false);
  }

  @override
  void onSystemDtmf(int callId, String digits) {
    if (_isCurrent(callId) && digits.isNotEmpty) dtmf(digits);
  }

  @override
  void onAudioRoutes(AudioRouteState state) {
    audioRoutes = state;
    notifyListeners();
  }

  @override
  void onAudioActivated() {
    // iOS: el audio de la llamada pudo abrirse antes de que CallKit activara la sesión.
    if (call != null && !call!.ended) {
      _guard(() => sip.setAudioDevices(capture: -1, playback: -1));
    }
  }

  @override
  void onNetworkChanged(List<String> dnsServers) {
    if (!_engineRunning) return;
    _guard(() async {
      if (dnsServers.isNotEmpty) await sip.setDnsServers(servers: dnsServers);
      if (account != null) await sip.networkChanged();
    });
  }

  // ---------- utilidades ----------

  void _log(String line) {
    if (kDebugMode) debugPrint('[sip] $line'); // ya redactado en Rust
    _logs.addLast('${DateTime.now().toIso8601String().substring(11, 23)} $line');
    while (_logs.length > _maxLogLines) {
      _logs.removeFirst();
    }
  }

  Future<void> _onCall(FutureOr<void> Function(CallInfo c) action) async {
    final c = call;
    if (c == null || c.ended) return;
    await _guard(() async => action(c));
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
