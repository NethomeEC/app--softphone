// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get appTitle => 'LibreVoice';

  @override
  String get tabKeypad => 'Telefono';

  @override
  String get tabRecents => 'Recenti';

  @override
  String get settings => 'Impostazioni';

  @override
  String get cancel => 'Annulla';

  @override
  String get delete => 'Elimina';

  @override
  String get close => 'Chiudi';

  @override
  String get retry => 'Riprova';

  @override
  String get configure => 'Configura';

  @override
  String get show => 'Mostra';

  @override
  String get hide => 'Nascondi';

  @override
  String get noAccount => 'Nessun account configurato';

  @override
  String get engineStartFailed => 'Impossibile avviare il motore SIP';

  @override
  String get regRegistered => 'Registrato';

  @override
  String get regRegistering => 'Registrazione…';

  @override
  String get regFailed => 'Non registrato';

  @override
  String get regDisconnected => 'Disconnesso';

  @override
  String regErrorAuth(int code) {
    return 'Nome utente o password errati ($code)';
  }

  @override
  String get regErrorNotFound => 'Utente non trovato (404)';

  @override
  String get regErrorTimeout => 'Il server non risponde (408)';

  @override
  String get regErrorConnection => 'Impossibile connettersi al server';

  @override
  String regErrorOther(int code, String reason) {
    return '$code $reason';
  }

  @override
  String tlsRejected(String detail) {
    return 'Certificato del server non valido: $detail';
  }

  @override
  String get tlsRejectedHint =>
      'Se il tuo server usa un certificato proprio o autofirmato, importa la sua CA in Impostazioni › Certificati attendibili.';

  @override
  String get dialHint => 'Numero o interno';

  @override
  String get dialDelete => 'Cancella cifra';

  @override
  String get dialCall => 'Chiama';

  @override
  String get errorCallInProgress => 'C’è già una chiamata in corso';

  @override
  String get errorMicPermission => 'Per chiamare serve l’accesso al microfono';

  @override
  String errorCallFailed(String detail) {
    return 'Impossibile chiamare: $detail';
  }

  @override
  String get callEnded => 'Chiamata terminata';

  @override
  String get callNotCompleted => 'Impossibile completare la chiamata';

  @override
  String callEndedReason(String reason) {
    return 'Chiamata terminata ($reason)';
  }

  @override
  String get callOnHold => 'In attesa';

  @override
  String get callRemoteHold => 'In attesa (remoto)';

  @override
  String get callCalling => 'Chiamata in corso…';

  @override
  String get callIncoming => 'Chiamata in arrivo';

  @override
  String get callRinging => 'Squilla…';

  @override
  String get callConnecting => 'Connessione…';

  @override
  String get callInProgress => 'In corso';

  @override
  String get audioEncrypted => 'Audio cifrato (SRTP)';

  @override
  String get audioNotEncrypted => 'Audio non cifrato';

  @override
  String get actionMute => 'Muto';

  @override
  String get actionHold => 'Attesa';

  @override
  String get actionKeypad => 'Tastiera';

  @override
  String get actionSpeaker => 'Altoparlante';

  @override
  String get actionAudio => 'Audio';

  @override
  String get actionAnswer => 'Rispondi';

  @override
  String get actionReject => 'Rifiuta';

  @override
  String get actionHangup => 'Riaggancia';

  @override
  String get audioRouteTitle => 'Uscita audio';

  @override
  String get routeEarpiece => 'Telefono';

  @override
  String get routeSpeaker => 'Altoparlante';

  @override
  String get routeBluetooth => 'Bluetooth';

  @override
  String get routeHeadset => 'Auricolari con filo';

  @override
  String get recentsEmpty => 'Ancora nessuna chiamata';

  @override
  String get recentsLocalOnly =>
      'La cronologia è salvata solo su questo dispositivo.';

  @override
  String get clearHistory => 'Cancella cronologia';

  @override
  String get clearHistoryTitle => 'Cancellare tutta la cronologia?';

  @override
  String get clearHistoryBody =>
      'Tutte le chiamate verranno rimosse da questo dispositivo.';

  @override
  String get historyMissed => 'Persa';

  @override
  String get historyRejected => 'Rifiutata';

  @override
  String get historyIncoming => 'In arrivo';

  @override
  String get historyOutgoing => 'In uscita';

  @override
  String get historyCancelled => 'Annullata';

  @override
  String get historyNotAnswered => 'Senza risposta';

  @override
  String get historyEncrypted => 'Cifrata';

  @override
  String get yesterday => 'Ieri';

  @override
  String get accountTitle => 'Account SIP';

  @override
  String get serverLabel => 'Dominio o server SIP';

  @override
  String get serverHint => 'pbx.esempio.it';

  @override
  String get serverTlsHelper =>
      'Con TLS deve corrispondere al certificato del server';

  @override
  String get invalidServer => 'Server non valido';

  @override
  String get userLabel => 'Nome utente / interno';

  @override
  String get invalidUser => 'Nome utente non valido';

  @override
  String get passwordLabel => 'Password';

  @override
  String get passwordKeep => 'Lascia vuoto per mantenere quella attuale';

  @override
  String get required => 'Obbligatorio';

  @override
  String get displayNameLabel => 'Nome visualizzato (facoltativo)';

  @override
  String get transportLabel => 'Trasporto';

  @override
  String get portLabel => 'Porta (facoltativa)';

  @override
  String get portHelper =>
      'Vuoto: quella del trasporto o quella indicata dal DNS (SRV)';

  @override
  String get invalidPort => 'Porta non valida';

  @override
  String get srtpLabel => 'Cifratura dell’audio (SRTP)';

  @override
  String get srtpMandatory => 'Obbligatoria';

  @override
  String get srtpOptional => 'Facoltativa (se il server la supporta)';

  @override
  String get srtpDisabled => 'Disattivata';

  @override
  String insecureTransportTitle(String transport) {
    return '$transport non cifra la segnalazione';
  }

  @override
  String get insecureTransportBody =>
      'Nome utente, numeri composti e chiavi dell’audio viaggiano in chiaro. Usa TLS se il tuo server lo consente.';

  @override
  String get advancedOptions => 'Opzioni avanzate';

  @override
  String get authUserLabel => 'Nome utente di autenticazione';

  @override
  String get authUserHelper => 'Solo se diverso dal nome utente / interno';

  @override
  String get proxyLabel => 'Proxy in uscita';

  @override
  String get proxyHint => 'proxy.esempio.it:5060';

  @override
  String get stunLabel => 'Server STUN';

  @override
  String get stunHint => 'stun.esempio.it:3478';

  @override
  String get stunHelper => 'Aiuta con l’audio dietro NAT';

  @override
  String get hostPortFormat => 'Formato: host o host:porta';

  @override
  String get saveAndConnect => 'Salva e connetti';

  @override
  String get logout => 'Esci (elimina la password)';

  @override
  String get settingsAccount => 'Account SIP';

  @override
  String get settingsAccountNone => 'Non configurato';

  @override
  String get settingsCertificates => 'Certificati attendibili';

  @override
  String settingsCertificatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count certificati personali',
      one: '1 certificato personale',
      zero: 'Solo autorità pubbliche',
    );
    return '$_temp0';
  }

  @override
  String get settingsAudioDevices => 'Dispositivi audio';

  @override
  String get settingsBackground => 'Ricevi chiamate in background';

  @override
  String get settingsBackgroundSubtitle =>
      'Mantiene l’account connesso con una notifica permanente.';

  @override
  String get settingsLanguage => 'Lingua';

  @override
  String get languageSystem => 'Quella di sistema';

  @override
  String get settingsLogs => 'Log di diagnostica';

  @override
  String get settingsAbout => 'Informazioni su LibreVoice';

  @override
  String get aboutBody =>
      'Softphone SIP libero, senza pubblicità e senza tracciamento. Licenza MPL-2.0.';

  @override
  String get certTitle => 'Certificati attendibili';

  @override
  String get certExplain =>
      'Se il tuo server usa un certificato proprio o autofirmato, importa la sua CA (file .pem, .crt o .cer). La verifica TLS resta attiva: viene aggiunto agli attendibili solo quel certificato.';

  @override
  String get certImport => 'Importa certificato';

  @override
  String get certEmpty => 'Non hai importato nessun certificato.';

  @override
  String get certInvalid => 'Il file non contiene certificati validi.';

  @override
  String certAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count certificati aggiunti',
      one: '1 certificato aggiunto',
    );
    return '$_temp0';
  }

  @override
  String get certAlreadyTrusted =>
      'Questo certificato era già stato importato.';

  @override
  String get certRemoveTitle => 'Rimuovere questo certificato?';

  @override
  String get certRemoveBody =>
      'Le connessioni TLS ai server che ne dipendono smetteranno di funzionare.';

  @override
  String get certRemove => 'Rimuovi';

  @override
  String certExpires(String date) {
    return 'Scade il $date';
  }

  @override
  String certExpired(String date) {
    return 'Scaduto il $date';
  }

  @override
  String get certFingerprint => 'Impronta SHA-256';

  @override
  String get audioInput => 'Microfono';

  @override
  String get audioOutput => 'Altoparlante / cuffie';

  @override
  String get audioSystemDefault => 'Predefinito di sistema';

  @override
  String get logsTitle => 'Log SIP';

  @override
  String get logsCopyAll => 'Copia tutto';

  @override
  String get logsCopied => 'Log copiati';

  @override
  String get actionTransfer => 'Trasferisci';

  @override
  String get transferTitle => 'Trasferisci chiamata';

  @override
  String get transferHint => 'Interno o numero';

  @override
  String callTransferring(String number) {
    return 'Trasferimento a $number…';
  }

  @override
  String callTransferred(String number) {
    return 'Trasferita a $number';
  }

  @override
  String transferFailed(String reason) {
    return 'Trasferimento non riuscito ($reason)';
  }

  @override
  String get tabContacts => 'Contatti';

  @override
  String get contactsSearch => 'Cerca contatti';

  @override
  String get contactsEmpty => 'Nessun contatto';

  @override
  String get contactsNoResults => 'Nessun risultato';

  @override
  String get contactsFavorites => 'Preferiti';

  @override
  String get contactsAll => 'Tutti';

  @override
  String get contactAdd => 'Nuovo contatto';

  @override
  String get contactEdit => 'Modifica contatto';

  @override
  String get contactName => 'Nome';

  @override
  String get contactNumber => 'Numero o interno';

  @override
  String get contactAddNumber => 'Aggiungi numero';

  @override
  String get contactNameRequired => 'Inserisci un nome';

  @override
  String get contactNumberRequired => 'Aggiungi almeno un numero';

  @override
  String get contactDeleteTitle => 'Eliminare il contatto?';

  @override
  String contactDeleteBody(String name) {
    return '$name verrà eliminato da LibreVoice.';
  }

  @override
  String get contactFavoriteAdd => 'Aggiungi ai preferiti';

  @override
  String get contactFavoriteRemove => 'Rimuovi dai preferiti';

  @override
  String get contactAddToContacts => 'Aggiungi ai contatti';

  @override
  String get contactFromDevice => 'Dal dispositivo';

  @override
  String get contactsDeviceTitle => 'Contatti del dispositivo';

  @override
  String get contactsDeviceBody =>
      'Mostra i contatti di sistema. Vengono letti solo su questo dispositivo e non vengono mai inviati altrove.';

  @override
  String get contactsDeviceAllow => 'Consenti';

  @override
  String get contactsDeviceDenied =>
      'Nessuna autorizzazione a leggere i contatti. Attivala nelle impostazioni di sistema.';

  @override
  String contactPickNumber(String name) {
    return 'Chiama $name';
  }

  @override
  String get save => 'Salva';

  @override
  String get edit => 'Modifica';

  @override
  String get actionHideKeypad => 'Nascondi tastierino';

  @override
  String get settingsSectionAccount => 'Account';

  @override
  String get settingsSectionCalls => 'Chiamate';

  @override
  String get settingsSectionGeneral => 'Generale';

  @override
  String get accountName => 'Nome dell\'account';

  @override
  String get accountNameHint => 'Ufficio';

  @override
  String get accountsTitle => 'Account SIP';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count account',
      one: '1 account',
      zero: 'Nessuno',
    );
    return '$_temp0';
  }

  @override
  String get accountAdd => 'Aggiungi account';

  @override
  String get accountEdit => 'Modifica account';

  @override
  String get accountDelete => 'Elimina account';

  @override
  String get accountDeleteBody =>
      'Impostazioni e password verranno eliminate da questo dispositivo.';

  @override
  String get presenceOnline => 'Online';

  @override
  String get presenceAway => 'Assente';

  @override
  String get presenceOffline => 'Offline';

  @override
  String callVia(String name) {
    return 'Tramite $name';
  }

  @override
  String errorAccountOffline(String name) {
    return 'L\'account $name non è connesso.';
  }

  @override
  String get accountsManage => 'Gestisci account';

  @override
  String get dialPasteNoNumber => 'Gli appunti non contengono un numero.';
}
