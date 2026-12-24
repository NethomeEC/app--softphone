// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'LibreVoice';

  @override
  String get tabKeypad => 'Teléfono';

  @override
  String get tabRecents => 'Recientes';

  @override
  String get settings => 'Ajustes';

  @override
  String get cancel => 'Cancelar';

  @override
  String get delete => 'Borrar';

  @override
  String get close => 'Cerrar';

  @override
  String get retry => 'Reintentar';

  @override
  String get configure => 'Configurar';

  @override
  String get show => 'Mostrar';

  @override
  String get hide => 'Ocultar';

  @override
  String get noAccount => 'Sin cuenta configurada';

  @override
  String get engineStartFailed => 'No se pudo iniciar el motor SIP';

  @override
  String get regRegistered => 'Registrado';

  @override
  String get regRegistering => 'Registrando…';

  @override
  String get regFailed => 'Sin registro';

  @override
  String get regDisconnected => 'Desconectado';

  @override
  String regErrorAuth(int code) {
    return 'Usuario o contraseña incorrectos ($code)';
  }

  @override
  String get regErrorNotFound => 'Usuario no encontrado (404)';

  @override
  String get regErrorTimeout => 'El servidor no responde (408)';

  @override
  String get regErrorConnection => 'No se pudo conectar con el servidor';

  @override
  String regErrorOther(int code, String reason) {
    return '$code $reason';
  }

  @override
  String tlsRejected(String detail) {
    return 'Certificado del servidor no válido: $detail';
  }

  @override
  String get tlsRejectedHint =>
      'Si tu servidor usa un certificado propio o autofirmado, importa su CA en Ajustes › Certificados de confianza.';

  @override
  String get dialHint => 'Número o extensión';

  @override
  String get dialDelete => 'Borrar dígito';

  @override
  String get dialCall => 'Llamar';

  @override
  String get errorCallInProgress => 'Ya hay una llamada en curso';

  @override
  String get errorMicPermission =>
      'Se necesita permiso de micrófono para llamar';

  @override
  String errorCallFailed(String detail) {
    return 'No se pudo llamar: $detail';
  }

  @override
  String get callEnded => 'Llamada finalizada';

  @override
  String get callNotCompleted => 'No se pudo completar la llamada';

  @override
  String callEndedReason(String reason) {
    return 'Llamada finalizada ($reason)';
  }

  @override
  String get callOnHold => 'En espera';

  @override
  String get callRemoteHold => 'En espera (remoto)';

  @override
  String get callCalling => 'Llamando…';

  @override
  String get callIncoming => 'Llamada entrante';

  @override
  String get callRinging => 'Sonando…';

  @override
  String get callConnecting => 'Conectando…';

  @override
  String get callInProgress => 'En curso';

  @override
  String get audioEncrypted => 'Audio cifrado (SRTP)';

  @override
  String get audioNotEncrypted => 'Audio sin cifrar';

  @override
  String get actionMute => 'Silencio';

  @override
  String get actionHold => 'Espera';

  @override
  String get actionKeypad => 'Teclado';

  @override
  String get actionSpeaker => 'Altavoz';

  @override
  String get actionAudio => 'Audio';

  @override
  String get actionAnswer => 'Contestar';

  @override
  String get actionReject => 'Rechazar';

  @override
  String get actionHangup => 'Colgar';

  @override
  String get audioRouteTitle => 'Salida de audio';

  @override
  String get routeEarpiece => 'Teléfono';

  @override
  String get routeSpeaker => 'Altavoz';

  @override
  String get routeBluetooth => 'Bluetooth';

  @override
  String get routeHeadset => 'Auriculares con cable';

  @override
  String get recentsEmpty => 'Aún no hay llamadas';

  @override
  String get recentsLocalOnly =>
      'El historial se guarda sólo en este dispositivo.';

  @override
  String get clearHistory => 'Borrar historial';

  @override
  String get clearHistoryTitle => '¿Borrar todo el historial?';

  @override
  String get clearHistoryBody =>
      'Se eliminan todas las llamadas de este dispositivo.';

  @override
  String get historyMissed => 'Perdida';

  @override
  String get historyRejected => 'Rechazada';

  @override
  String get historyIncoming => 'Entrante';

  @override
  String get historyOutgoing => 'Saliente';

  @override
  String get historyCancelled => 'Cancelada';

  @override
  String get historyNotAnswered => 'No contestada';

  @override
  String get historyEncrypted => 'Cifrada';

  @override
  String get yesterday => 'Ayer';

  @override
  String get accountTitle => 'Cuenta SIP';

  @override
  String get serverLabel => 'Dominio o servidor SIP';

  @override
  String get serverHint => 'pbx.ejemplo.com';

  @override
  String get serverTlsHelper =>
      'Con TLS debe coincidir con el certificado del servidor';

  @override
  String get invalidServer => 'Servidor inválido';

  @override
  String get userLabel => 'Usuario / extensión';

  @override
  String get invalidUser => 'Usuario inválido';

  @override
  String get passwordLabel => 'Contraseña';

  @override
  String get passwordKeep => 'Déjala vacía para mantener la actual';

  @override
  String get required => 'Obligatorio';

  @override
  String get displayNameLabel => 'Nombre visible (opcional)';

  @override
  String get transportLabel => 'Transporte';

  @override
  String get portLabel => 'Puerto (opcional)';

  @override
  String get portHelper =>
      'Vacío: el del transporte o el que indique el DNS (SRV)';

  @override
  String get invalidPort => 'Puerto inválido';

  @override
  String get srtpLabel => 'Cifrado del audio (SRTP)';

  @override
  String get srtpMandatory => 'Obligatorio';

  @override
  String get srtpOptional => 'Opcional (si el servidor lo admite)';

  @override
  String get srtpDisabled => 'Desactivado';

  @override
  String insecureTransportTitle(String transport) {
    return '$transport no cifra la señalización';
  }

  @override
  String get insecureTransportBody =>
      'Usuario, números marcados y claves del audio viajan sin cifrar. Usa TLS si tu servidor lo permite.';

  @override
  String get advancedOptions => 'Opciones avanzadas';

  @override
  String get authUserLabel => 'Usuario de autenticación';

  @override
  String get authUserHelper => 'Sólo si es distinto del usuario / extensión';

  @override
  String get proxyLabel => 'Proxy de salida';

  @override
  String get proxyHint => 'proxy.ejemplo.com:5060';

  @override
  String get stunLabel => 'Servidor STUN';

  @override
  String get stunHint => 'stun.ejemplo.com:3478';

  @override
  String get stunHelper => 'Ayuda con el audio detrás de NAT';

  @override
  String get hostPortFormat => 'Formato: host o host:puerto';

  @override
  String get saveAndConnect => 'Guardar y conectar';

  @override
  String get logout => 'Cerrar sesión (borra la contraseña)';

  @override
  String get settingsAccount => 'Cuenta SIP';

  @override
  String get settingsAccountNone => 'Sin configurar';

  @override
  String get settingsCertificates => 'Certificados de confianza';

  @override
  String settingsCertificatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count certificados propios',
      one: '1 certificado propio',
      zero: 'Sólo las autoridades públicas',
    );
    return '$_temp0';
  }

  @override
  String get settingsAudioDevices => 'Dispositivos de audio';

  @override
  String get settingsBackground => 'Recibir llamadas en segundo plano';

  @override
  String get settingsBackgroundSubtitle =>
      'Mantiene la cuenta conectada con una notificación permanente.';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get languageSystem => 'El del sistema';

  @override
  String get settingsLogs => 'Registros de diagnóstico';

  @override
  String get settingsAbout => 'Acerca de LibreVoice';

  @override
  String get aboutBody =>
      'Softphone SIP libre, sin publicidad y sin rastreo. Licencia MPL-2.0.';

  @override
  String get certTitle => 'Certificados de confianza';

  @override
  String get certExplain =>
      'Si tu servidor usa un certificado propio o autofirmado, importa su CA (archivo .pem, .crt o .cer). La verificación TLS sigue activa: sólo se añade ese certificado a los de confianza.';

  @override
  String get certImport => 'Importar certificado';

  @override
  String get certEmpty => 'No has importado ningún certificado.';

  @override
  String get certInvalid => 'El archivo no contiene certificados válidos.';

  @override
  String certAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se añadieron $count certificados',
      one: 'Se añadió 1 certificado',
    );
    return '$_temp0';
  }

  @override
  String get certAlreadyTrusted => 'Ese certificado ya estaba importado.';

  @override
  String get certRemoveTitle => '¿Quitar este certificado?';

  @override
  String get certRemoveBody =>
      'Las conexiones TLS a servidores que dependan de él dejarán de funcionar.';

  @override
  String get certRemove => 'Quitar';

  @override
  String certExpires(String date) {
    return 'Caduca el $date';
  }

  @override
  String certExpired(String date) {
    return 'Caducado el $date';
  }

  @override
  String get certFingerprint => 'Huella SHA-256';

  @override
  String get audioInput => 'Micrófono';

  @override
  String get audioOutput => 'Altavoz / auriculares';

  @override
  String get audioSystemDefault => 'Predeterminado del sistema';

  @override
  String get logsTitle => 'Registros SIP';

  @override
  String get logsCopyAll => 'Copiar todo';

  @override
  String get logsCopied => 'Registros copiados';

  @override
  String get actionTransfer => 'Transferir';

  @override
  String get transferTitle => 'Transferir llamada';

  @override
  String get transferHint => 'Extensión o número';

  @override
  String callTransferring(String number) {
    return 'Transfiriendo a $number…';
  }

  @override
  String callTransferred(String number) {
    return 'Transferida a $number';
  }

  @override
  String transferFailed(String reason) {
    return 'No se pudo transferir ($reason)';
  }

  @override
  String get tabContacts => 'Contactos';

  @override
  String get contactsSearch => 'Buscar contactos';

  @override
  String get contactsEmpty => 'Aún no hay contactos';

  @override
  String get contactsNoResults => 'Sin resultados';

  @override
  String get contactsFavorites => 'Favoritos';

  @override
  String get contactsAll => 'Todos';

  @override
  String get contactAdd => 'Nuevo contacto';

  @override
  String get contactEdit => 'Editar contacto';

  @override
  String get contactName => 'Nombre';

  @override
  String get contactNumber => 'Número o extensión';

  @override
  String get contactAddNumber => 'Añadir número';

  @override
  String get contactNameRequired => 'Escribe un nombre';

  @override
  String get contactNumberRequired => 'Añade al menos un número';

  @override
  String get contactDeleteTitle => '¿Eliminar contacto?';

  @override
  String contactDeleteBody(String name) {
    return 'Se eliminará $name de LibreVoice.';
  }

  @override
  String get contactFavoriteAdd => 'Añadir a favoritos';

  @override
  String get contactFavoriteRemove => 'Quitar de favoritos';

  @override
  String get contactAddToContacts => 'Añadir a contactos';

  @override
  String get contactFromDevice => 'Del dispositivo';

  @override
  String get contactsDeviceTitle => 'Contactos del dispositivo';

  @override
  String get contactsDeviceBody =>
      'Muestra los contactos del sistema. Se leen sólo en este dispositivo y nunca se envían a ningún sitio.';

  @override
  String get contactsDeviceAllow => 'Permitir';

  @override
  String get contactsDeviceDenied =>
      'Sin permiso para leer los contactos. Actívalo en los ajustes del sistema.';

  @override
  String contactPickNumber(String name) {
    return 'Llamar a $name';
  }

  @override
  String get save => 'Guardar';

  @override
  String get edit => 'Editar';

  @override
  String get actionHideKeypad => 'Ocultar teclado';

  @override
  String get settingsSectionAccount => 'Cuenta';

  @override
  String get settingsSectionCalls => 'Llamadas';

  @override
  String get settingsSectionGeneral => 'General';

  @override
  String get accountName => 'Nombre de la cuenta';

  @override
  String get accountNameHint => 'Oficina';

  @override
  String get accountsTitle => 'Cuentas SIP';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuentas',
      one: '1 cuenta',
      zero: 'Ninguna',
    );
    return '$_temp0';
  }

  @override
  String get accountAdd => 'Añadir cuenta';

  @override
  String get accountEdit => 'Editar cuenta';

  @override
  String get accountDelete => 'Eliminar cuenta';

  @override
  String get accountDeleteBody =>
      'Se borrarán sus datos y su contraseña de este dispositivo.';

  @override
  String get presenceOnline => 'Conectada';

  @override
  String get presenceAway => 'Ausente';

  @override
  String get presenceOffline => 'Desconectada';

  @override
  String callVia(String name) {
    return 'Por $name';
  }

  @override
  String errorAccountOffline(String name) {
    return 'La cuenta $name no está conectada.';
  }

  @override
  String get accountsManage => 'Gestionar cuentas';

  @override
  String get dialPasteNoNumber => 'El portapapeles no contiene un número.';
}
