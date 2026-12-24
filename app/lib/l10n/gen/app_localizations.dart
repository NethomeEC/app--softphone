import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('es'),
    Locale('de'),
    Locale('en'),
    Locale('fr'),
    Locale('it'),
    Locale('pt'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In es, this message translates to:
  /// **'LibreVoice'**
  String get appTitle;

  /// No description provided for @tabKeypad.
  ///
  /// In es, this message translates to:
  /// **'Teléfono'**
  String get tabKeypad;

  /// No description provided for @tabRecents.
  ///
  /// In es, this message translates to:
  /// **'Recientes'**
  String get tabRecents;

  /// No description provided for @settings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get settings;

  /// No description provided for @cancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get delete;

  /// No description provided for @close.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get close;

  /// No description provided for @retry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get retry;

  /// No description provided for @configure.
  ///
  /// In es, this message translates to:
  /// **'Configurar'**
  String get configure;

  /// No description provided for @show.
  ///
  /// In es, this message translates to:
  /// **'Mostrar'**
  String get show;

  /// No description provided for @hide.
  ///
  /// In es, this message translates to:
  /// **'Ocultar'**
  String get hide;

  /// No description provided for @noAccount.
  ///
  /// In es, this message translates to:
  /// **'Sin cuenta configurada'**
  String get noAccount;

  /// No description provided for @engineStartFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo iniciar el motor SIP'**
  String get engineStartFailed;

  /// No description provided for @regRegistered.
  ///
  /// In es, this message translates to:
  /// **'Registrado'**
  String get regRegistered;

  /// No description provided for @regRegistering.
  ///
  /// In es, this message translates to:
  /// **'Registrando…'**
  String get regRegistering;

  /// No description provided for @regFailed.
  ///
  /// In es, this message translates to:
  /// **'Sin registro'**
  String get regFailed;

  /// No description provided for @regDisconnected.
  ///
  /// In es, this message translates to:
  /// **'Desconectado'**
  String get regDisconnected;

  /// No description provided for @regErrorAuth.
  ///
  /// In es, this message translates to:
  /// **'Usuario o contraseña incorrectos ({code})'**
  String regErrorAuth(int code);

  /// No description provided for @regErrorNotFound.
  ///
  /// In es, this message translates to:
  /// **'Usuario no encontrado (404)'**
  String get regErrorNotFound;

  /// No description provided for @regErrorTimeout.
  ///
  /// In es, this message translates to:
  /// **'El servidor no responde (408)'**
  String get regErrorTimeout;

  /// No description provided for @regErrorConnection.
  ///
  /// In es, this message translates to:
  /// **'No se pudo conectar con el servidor'**
  String get regErrorConnection;

  /// No description provided for @regErrorOther.
  ///
  /// In es, this message translates to:
  /// **'{code} {reason}'**
  String regErrorOther(int code, String reason);

  /// No description provided for @tlsRejected.
  ///
  /// In es, this message translates to:
  /// **'Certificado del servidor no válido: {detail}'**
  String tlsRejected(String detail);

  /// No description provided for @tlsRejectedHint.
  ///
  /// In es, this message translates to:
  /// **'Si tu servidor usa un certificado propio o autofirmado, importa su CA en Ajustes › Certificados de confianza.'**
  String get tlsRejectedHint;

  /// No description provided for @dialHint.
  ///
  /// In es, this message translates to:
  /// **'Número o extensión'**
  String get dialHint;

  /// No description provided for @dialDelete.
  ///
  /// In es, this message translates to:
  /// **'Borrar dígito'**
  String get dialDelete;

  /// No description provided for @dialCall.
  ///
  /// In es, this message translates to:
  /// **'Llamar'**
  String get dialCall;

  /// No description provided for @errorCallInProgress.
  ///
  /// In es, this message translates to:
  /// **'Ya hay una llamada en curso'**
  String get errorCallInProgress;

  /// No description provided for @errorMicPermission.
  ///
  /// In es, this message translates to:
  /// **'Se necesita permiso de micrófono para llamar'**
  String get errorMicPermission;

  /// No description provided for @errorCallFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo llamar: {detail}'**
  String errorCallFailed(String detail);

  /// No description provided for @callEnded.
  ///
  /// In es, this message translates to:
  /// **'Llamada finalizada'**
  String get callEnded;

  /// No description provided for @callNotCompleted.
  ///
  /// In es, this message translates to:
  /// **'No se pudo completar la llamada'**
  String get callNotCompleted;

  /// No description provided for @callEndedReason.
  ///
  /// In es, this message translates to:
  /// **'Llamada finalizada ({reason})'**
  String callEndedReason(String reason);

  /// No description provided for @callOnHold.
  ///
  /// In es, this message translates to:
  /// **'En espera'**
  String get callOnHold;

  /// No description provided for @callRemoteHold.
  ///
  /// In es, this message translates to:
  /// **'En espera (remoto)'**
  String get callRemoteHold;

  /// No description provided for @callCalling.
  ///
  /// In es, this message translates to:
  /// **'Llamando…'**
  String get callCalling;

  /// No description provided for @callIncoming.
  ///
  /// In es, this message translates to:
  /// **'Llamada entrante'**
  String get callIncoming;

  /// No description provided for @callRinging.
  ///
  /// In es, this message translates to:
  /// **'Sonando…'**
  String get callRinging;

  /// No description provided for @callConnecting.
  ///
  /// In es, this message translates to:
  /// **'Conectando…'**
  String get callConnecting;

  /// No description provided for @callInProgress.
  ///
  /// In es, this message translates to:
  /// **'En curso'**
  String get callInProgress;

  /// No description provided for @audioEncrypted.
  ///
  /// In es, this message translates to:
  /// **'Audio cifrado (SRTP)'**
  String get audioEncrypted;

  /// No description provided for @audioNotEncrypted.
  ///
  /// In es, this message translates to:
  /// **'Audio sin cifrar'**
  String get audioNotEncrypted;

  /// No description provided for @actionMute.
  ///
  /// In es, this message translates to:
  /// **'Silencio'**
  String get actionMute;

  /// No description provided for @actionHold.
  ///
  /// In es, this message translates to:
  /// **'Espera'**
  String get actionHold;

  /// No description provided for @actionKeypad.
  ///
  /// In es, this message translates to:
  /// **'Teclado'**
  String get actionKeypad;

  /// No description provided for @actionSpeaker.
  ///
  /// In es, this message translates to:
  /// **'Altavoz'**
  String get actionSpeaker;

  /// No description provided for @actionAudio.
  ///
  /// In es, this message translates to:
  /// **'Audio'**
  String get actionAudio;

  /// No description provided for @actionAnswer.
  ///
  /// In es, this message translates to:
  /// **'Contestar'**
  String get actionAnswer;

  /// No description provided for @actionReject.
  ///
  /// In es, this message translates to:
  /// **'Rechazar'**
  String get actionReject;

  /// No description provided for @actionHangup.
  ///
  /// In es, this message translates to:
  /// **'Colgar'**
  String get actionHangup;

  /// No description provided for @audioRouteTitle.
  ///
  /// In es, this message translates to:
  /// **'Salida de audio'**
  String get audioRouteTitle;

  /// No description provided for @routeEarpiece.
  ///
  /// In es, this message translates to:
  /// **'Teléfono'**
  String get routeEarpiece;

  /// No description provided for @routeSpeaker.
  ///
  /// In es, this message translates to:
  /// **'Altavoz'**
  String get routeSpeaker;

  /// No description provided for @routeBluetooth.
  ///
  /// In es, this message translates to:
  /// **'Bluetooth'**
  String get routeBluetooth;

  /// No description provided for @routeHeadset.
  ///
  /// In es, this message translates to:
  /// **'Auriculares con cable'**
  String get routeHeadset;

  /// No description provided for @recentsEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay llamadas'**
  String get recentsEmpty;

  /// No description provided for @recentsLocalOnly.
  ///
  /// In es, this message translates to:
  /// **'El historial se guarda sólo en este dispositivo.'**
  String get recentsLocalOnly;

  /// No description provided for @clearHistory.
  ///
  /// In es, this message translates to:
  /// **'Borrar historial'**
  String get clearHistory;

  /// No description provided for @clearHistoryTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar todo el historial?'**
  String get clearHistoryTitle;

  /// No description provided for @clearHistoryBody.
  ///
  /// In es, this message translates to:
  /// **'Se eliminan todas las llamadas de este dispositivo.'**
  String get clearHistoryBody;

  /// No description provided for @historyMissed.
  ///
  /// In es, this message translates to:
  /// **'Perdida'**
  String get historyMissed;

  /// No description provided for @historyRejected.
  ///
  /// In es, this message translates to:
  /// **'Rechazada'**
  String get historyRejected;

  /// No description provided for @historyIncoming.
  ///
  /// In es, this message translates to:
  /// **'Entrante'**
  String get historyIncoming;

  /// No description provided for @historyOutgoing.
  ///
  /// In es, this message translates to:
  /// **'Saliente'**
  String get historyOutgoing;

  /// No description provided for @historyCancelled.
  ///
  /// In es, this message translates to:
  /// **'Cancelada'**
  String get historyCancelled;

  /// No description provided for @historyNotAnswered.
  ///
  /// In es, this message translates to:
  /// **'No contestada'**
  String get historyNotAnswered;

  /// No description provided for @historyEncrypted.
  ///
  /// In es, this message translates to:
  /// **'Cifrada'**
  String get historyEncrypted;

  /// No description provided for @yesterday.
  ///
  /// In es, this message translates to:
  /// **'Ayer'**
  String get yesterday;

  /// No description provided for @accountTitle.
  ///
  /// In es, this message translates to:
  /// **'Cuenta SIP'**
  String get accountTitle;

  /// No description provided for @serverLabel.
  ///
  /// In es, this message translates to:
  /// **'Dominio o servidor SIP'**
  String get serverLabel;

  /// No description provided for @serverHint.
  ///
  /// In es, this message translates to:
  /// **'pbx.ejemplo.com'**
  String get serverHint;

  /// No description provided for @serverTlsHelper.
  ///
  /// In es, this message translates to:
  /// **'Con TLS debe coincidir con el certificado del servidor'**
  String get serverTlsHelper;

  /// No description provided for @invalidServer.
  ///
  /// In es, this message translates to:
  /// **'Servidor inválido'**
  String get invalidServer;

  /// No description provided for @userLabel.
  ///
  /// In es, this message translates to:
  /// **'Usuario / extensión'**
  String get userLabel;

  /// No description provided for @invalidUser.
  ///
  /// In es, this message translates to:
  /// **'Usuario inválido'**
  String get invalidUser;

  /// No description provided for @passwordLabel.
  ///
  /// In es, this message translates to:
  /// **'Contraseña'**
  String get passwordLabel;

  /// No description provided for @passwordKeep.
  ///
  /// In es, this message translates to:
  /// **'Déjala vacía para mantener la actual'**
  String get passwordKeep;

  /// No description provided for @required.
  ///
  /// In es, this message translates to:
  /// **'Obligatorio'**
  String get required;

  /// No description provided for @displayNameLabel.
  ///
  /// In es, this message translates to:
  /// **'Nombre visible (opcional)'**
  String get displayNameLabel;

  /// No description provided for @transportLabel.
  ///
  /// In es, this message translates to:
  /// **'Transporte'**
  String get transportLabel;

  /// No description provided for @portLabel.
  ///
  /// In es, this message translates to:
  /// **'Puerto (opcional)'**
  String get portLabel;

  /// No description provided for @portHelper.
  ///
  /// In es, this message translates to:
  /// **'Vacío: el del transporte o el que indique el DNS (SRV)'**
  String get portHelper;

  /// No description provided for @invalidPort.
  ///
  /// In es, this message translates to:
  /// **'Puerto inválido'**
  String get invalidPort;

  /// No description provided for @srtpLabel.
  ///
  /// In es, this message translates to:
  /// **'Cifrado del audio (SRTP)'**
  String get srtpLabel;

  /// No description provided for @srtpMandatory.
  ///
  /// In es, this message translates to:
  /// **'Obligatorio'**
  String get srtpMandatory;

  /// No description provided for @srtpOptional.
  ///
  /// In es, this message translates to:
  /// **'Opcional (si el servidor lo admite)'**
  String get srtpOptional;

  /// No description provided for @srtpDisabled.
  ///
  /// In es, this message translates to:
  /// **'Desactivado'**
  String get srtpDisabled;

  /// No description provided for @insecureTransportTitle.
  ///
  /// In es, this message translates to:
  /// **'{transport} no cifra la señalización'**
  String insecureTransportTitle(String transport);

  /// No description provided for @insecureTransportBody.
  ///
  /// In es, this message translates to:
  /// **'Usuario, números marcados y claves del audio viajan sin cifrar. Usa TLS si tu servidor lo permite.'**
  String get insecureTransportBody;

  /// No description provided for @advancedOptions.
  ///
  /// In es, this message translates to:
  /// **'Opciones avanzadas'**
  String get advancedOptions;

  /// No description provided for @authUserLabel.
  ///
  /// In es, this message translates to:
  /// **'Usuario de autenticación'**
  String get authUserLabel;

  /// No description provided for @authUserHelper.
  ///
  /// In es, this message translates to:
  /// **'Sólo si es distinto del usuario / extensión'**
  String get authUserHelper;

  /// No description provided for @proxyLabel.
  ///
  /// In es, this message translates to:
  /// **'Proxy de salida'**
  String get proxyLabel;

  /// No description provided for @proxyHint.
  ///
  /// In es, this message translates to:
  /// **'proxy.ejemplo.com:5060'**
  String get proxyHint;

  /// No description provided for @stunLabel.
  ///
  /// In es, this message translates to:
  /// **'Servidor STUN'**
  String get stunLabel;

  /// No description provided for @stunHint.
  ///
  /// In es, this message translates to:
  /// **'stun.ejemplo.com:3478'**
  String get stunHint;

  /// No description provided for @stunHelper.
  ///
  /// In es, this message translates to:
  /// **'Ayuda con el audio detrás de NAT'**
  String get stunHelper;

  /// No description provided for @hostPortFormat.
  ///
  /// In es, this message translates to:
  /// **'Formato: host o host:puerto'**
  String get hostPortFormat;

  /// No description provided for @saveAndConnect.
  ///
  /// In es, this message translates to:
  /// **'Guardar y conectar'**
  String get saveAndConnect;

  /// No description provided for @logout.
  ///
  /// In es, this message translates to:
  /// **'Cerrar sesión (borra la contraseña)'**
  String get logout;

  /// No description provided for @settingsAccount.
  ///
  /// In es, this message translates to:
  /// **'Cuenta SIP'**
  String get settingsAccount;

  /// No description provided for @settingsAccountNone.
  ///
  /// In es, this message translates to:
  /// **'Sin configurar'**
  String get settingsAccountNone;

  /// No description provided for @settingsCertificates.
  ///
  /// In es, this message translates to:
  /// **'Certificados de confianza'**
  String get settingsCertificates;

  /// No description provided for @settingsCertificatesCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Sólo las autoridades públicas} =1{1 certificado propio} other{{count} certificados propios}}'**
  String settingsCertificatesCount(int count);

  /// No description provided for @settingsAudioDevices.
  ///
  /// In es, this message translates to:
  /// **'Dispositivos de audio'**
  String get settingsAudioDevices;

  /// No description provided for @settingsBackground.
  ///
  /// In es, this message translates to:
  /// **'Recibir llamadas en segundo plano'**
  String get settingsBackground;

  /// No description provided for @settingsBackgroundSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Mantiene la cuenta conectada con una notificación permanente.'**
  String get settingsBackgroundSubtitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get settingsLanguage;

  /// No description provided for @languageSystem.
  ///
  /// In es, this message translates to:
  /// **'El del sistema'**
  String get languageSystem;

  /// No description provided for @settingsLogs.
  ///
  /// In es, this message translates to:
  /// **'Registros de diagnóstico'**
  String get settingsLogs;

  /// No description provided for @settingsAbout.
  ///
  /// In es, this message translates to:
  /// **'Acerca de LibreVoice'**
  String get settingsAbout;

  /// No description provided for @aboutBody.
  ///
  /// In es, this message translates to:
  /// **'Softphone SIP libre, sin publicidad y sin rastreo. Licencia MPL-2.0.'**
  String get aboutBody;

  /// No description provided for @certTitle.
  ///
  /// In es, this message translates to:
  /// **'Certificados de confianza'**
  String get certTitle;

  /// No description provided for @certExplain.
  ///
  /// In es, this message translates to:
  /// **'Si tu servidor usa un certificado propio o autofirmado, importa su CA (archivo .pem, .crt o .cer). La verificación TLS sigue activa: sólo se añade ese certificado a los de confianza.'**
  String get certExplain;

  /// No description provided for @certImport.
  ///
  /// In es, this message translates to:
  /// **'Importar certificado'**
  String get certImport;

  /// No description provided for @certEmpty.
  ///
  /// In es, this message translates to:
  /// **'No has importado ningún certificado.'**
  String get certEmpty;

  /// No description provided for @certInvalid.
  ///
  /// In es, this message translates to:
  /// **'El archivo no contiene certificados válidos.'**
  String get certInvalid;

  /// No description provided for @certAdded.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Se añadió 1 certificado} other{Se añadieron {count} certificados}}'**
  String certAdded(int count);

  /// No description provided for @certAlreadyTrusted.
  ///
  /// In es, this message translates to:
  /// **'Ese certificado ya estaba importado.'**
  String get certAlreadyTrusted;

  /// No description provided for @certRemoveTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Quitar este certificado?'**
  String get certRemoveTitle;

  /// No description provided for @certRemoveBody.
  ///
  /// In es, this message translates to:
  /// **'Las conexiones TLS a servidores que dependan de él dejarán de funcionar.'**
  String get certRemoveBody;

  /// No description provided for @certRemove.
  ///
  /// In es, this message translates to:
  /// **'Quitar'**
  String get certRemove;

  /// No description provided for @certExpires.
  ///
  /// In es, this message translates to:
  /// **'Caduca el {date}'**
  String certExpires(String date);

  /// No description provided for @certExpired.
  ///
  /// In es, this message translates to:
  /// **'Caducado el {date}'**
  String certExpired(String date);

  /// No description provided for @certFingerprint.
  ///
  /// In es, this message translates to:
  /// **'Huella SHA-256'**
  String get certFingerprint;

  /// No description provided for @audioInput.
  ///
  /// In es, this message translates to:
  /// **'Micrófono'**
  String get audioInput;

  /// No description provided for @audioOutput.
  ///
  /// In es, this message translates to:
  /// **'Altavoz / auriculares'**
  String get audioOutput;

  /// No description provided for @audioSystemDefault.
  ///
  /// In es, this message translates to:
  /// **'Predeterminado del sistema'**
  String get audioSystemDefault;

  /// No description provided for @logsTitle.
  ///
  /// In es, this message translates to:
  /// **'Registros SIP'**
  String get logsTitle;

  /// No description provided for @logsCopyAll.
  ///
  /// In es, this message translates to:
  /// **'Copiar todo'**
  String get logsCopyAll;

  /// No description provided for @logsCopied.
  ///
  /// In es, this message translates to:
  /// **'Registros copiados'**
  String get logsCopied;

  /// No description provided for @actionTransfer.
  ///
  /// In es, this message translates to:
  /// **'Transferir'**
  String get actionTransfer;

  /// No description provided for @transferTitle.
  ///
  /// In es, this message translates to:
  /// **'Transferir llamada'**
  String get transferTitle;

  /// No description provided for @transferHint.
  ///
  /// In es, this message translates to:
  /// **'Extensión o número'**
  String get transferHint;

  /// No description provided for @callTransferring.
  ///
  /// In es, this message translates to:
  /// **'Transfiriendo a {number}…'**
  String callTransferring(String number);

  /// No description provided for @callTransferred.
  ///
  /// In es, this message translates to:
  /// **'Transferida a {number}'**
  String callTransferred(String number);

  /// No description provided for @transferFailed.
  ///
  /// In es, this message translates to:
  /// **'No se pudo transferir ({reason})'**
  String transferFailed(String reason);

  /// No description provided for @tabContacts.
  ///
  /// In es, this message translates to:
  /// **'Contactos'**
  String get tabContacts;

  /// No description provided for @contactsSearch.
  ///
  /// In es, this message translates to:
  /// **'Buscar contactos'**
  String get contactsSearch;

  /// No description provided for @contactsEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay contactos'**
  String get contactsEmpty;

  /// No description provided for @contactsNoResults.
  ///
  /// In es, this message translates to:
  /// **'Sin resultados'**
  String get contactsNoResults;

  /// No description provided for @contactsFavorites.
  ///
  /// In es, this message translates to:
  /// **'Favoritos'**
  String get contactsFavorites;

  /// No description provided for @contactsAll.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get contactsAll;

  /// No description provided for @contactAdd.
  ///
  /// In es, this message translates to:
  /// **'Nuevo contacto'**
  String get contactAdd;

  /// No description provided for @contactEdit.
  ///
  /// In es, this message translates to:
  /// **'Editar contacto'**
  String get contactEdit;

  /// No description provided for @contactName.
  ///
  /// In es, this message translates to:
  /// **'Nombre'**
  String get contactName;

  /// No description provided for @contactNumber.
  ///
  /// In es, this message translates to:
  /// **'Número o extensión'**
  String get contactNumber;

  /// No description provided for @contactAddNumber.
  ///
  /// In es, this message translates to:
  /// **'Añadir número'**
  String get contactAddNumber;

  /// No description provided for @contactNameRequired.
  ///
  /// In es, this message translates to:
  /// **'Escribe un nombre'**
  String get contactNameRequired;

  /// No description provided for @contactNumberRequired.
  ///
  /// In es, this message translates to:
  /// **'Añade al menos un número'**
  String get contactNumberRequired;

  /// No description provided for @contactDeleteTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar contacto?'**
  String get contactDeleteTitle;

  /// No description provided for @contactDeleteBody.
  ///
  /// In es, this message translates to:
  /// **'Se eliminará {name} de LibreVoice.'**
  String contactDeleteBody(String name);

  /// No description provided for @contactFavoriteAdd.
  ///
  /// In es, this message translates to:
  /// **'Añadir a favoritos'**
  String get contactFavoriteAdd;

  /// No description provided for @contactFavoriteRemove.
  ///
  /// In es, this message translates to:
  /// **'Quitar de favoritos'**
  String get contactFavoriteRemove;

  /// No description provided for @contactAddToContacts.
  ///
  /// In es, this message translates to:
  /// **'Añadir a contactos'**
  String get contactAddToContacts;

  /// No description provided for @contactFromDevice.
  ///
  /// In es, this message translates to:
  /// **'Del dispositivo'**
  String get contactFromDevice;

  /// No description provided for @contactsDeviceTitle.
  ///
  /// In es, this message translates to:
  /// **'Contactos del dispositivo'**
  String get contactsDeviceTitle;

  /// No description provided for @contactsDeviceBody.
  ///
  /// In es, this message translates to:
  /// **'Muestra los contactos del sistema. Se leen sólo en este dispositivo y nunca se envían a ningún sitio.'**
  String get contactsDeviceBody;

  /// No description provided for @contactsDeviceAllow.
  ///
  /// In es, this message translates to:
  /// **'Permitir'**
  String get contactsDeviceAllow;

  /// No description provided for @contactsDeviceDenied.
  ///
  /// In es, this message translates to:
  /// **'Sin permiso para leer los contactos. Actívalo en los ajustes del sistema.'**
  String get contactsDeviceDenied;

  /// No description provided for @contactPickNumber.
  ///
  /// In es, this message translates to:
  /// **'Llamar a {name}'**
  String contactPickNumber(String name);

  /// No description provided for @save.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get save;

  /// No description provided for @edit.
  ///
  /// In es, this message translates to:
  /// **'Editar'**
  String get edit;

  /// No description provided for @actionHideKeypad.
  ///
  /// In es, this message translates to:
  /// **'Ocultar teclado'**
  String get actionHideKeypad;

  /// No description provided for @settingsSectionAccount.
  ///
  /// In es, this message translates to:
  /// **'Cuenta'**
  String get settingsSectionAccount;

  /// No description provided for @settingsSectionCalls.
  ///
  /// In es, this message translates to:
  /// **'Llamadas'**
  String get settingsSectionCalls;

  /// No description provided for @settingsSectionGeneral.
  ///
  /// In es, this message translates to:
  /// **'General'**
  String get settingsSectionGeneral;

  /// No description provided for @accountName.
  ///
  /// In es, this message translates to:
  /// **'Nombre de la cuenta'**
  String get accountName;

  /// No description provided for @accountNameHint.
  ///
  /// In es, this message translates to:
  /// **'Oficina'**
  String get accountNameHint;

  /// No description provided for @accountsTitle.
  ///
  /// In es, this message translates to:
  /// **'Cuentas SIP'**
  String get accountsTitle;

  /// No description provided for @accountsCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Ninguna} =1{1 cuenta} other{{count} cuentas}}'**
  String accountsCount(int count);

  /// No description provided for @accountAdd.
  ///
  /// In es, this message translates to:
  /// **'Añadir cuenta'**
  String get accountAdd;

  /// No description provided for @accountEdit.
  ///
  /// In es, this message translates to:
  /// **'Editar cuenta'**
  String get accountEdit;

  /// No description provided for @accountDelete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar cuenta'**
  String get accountDelete;

  /// No description provided for @accountDeleteBody.
  ///
  /// In es, this message translates to:
  /// **'Se borrarán sus datos y su contraseña de este dispositivo.'**
  String get accountDeleteBody;

  /// No description provided for @presenceOnline.
  ///
  /// In es, this message translates to:
  /// **'Conectada'**
  String get presenceOnline;

  /// No description provided for @presenceAway.
  ///
  /// In es, this message translates to:
  /// **'Ausente'**
  String get presenceAway;

  /// No description provided for @presenceOffline.
  ///
  /// In es, this message translates to:
  /// **'Desconectada'**
  String get presenceOffline;

  /// No description provided for @callVia.
  ///
  /// In es, this message translates to:
  /// **'Por {name}'**
  String callVia(String name);

  /// No description provided for @errorAccountOffline.
  ///
  /// In es, this message translates to:
  /// **'La cuenta {name} no está conectada.'**
  String errorAccountOffline(String name);

  /// No description provided for @accountsManage.
  ///
  /// In es, this message translates to:
  /// **'Gestionar cuentas'**
  String get accountsManage;

  /// No description provided for @dialPasteNoNumber.
  ///
  /// In es, this message translates to:
  /// **'El portapapeles no contiene un número.'**
  String get dialPasteNoNumber;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'it',
    'pt',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
