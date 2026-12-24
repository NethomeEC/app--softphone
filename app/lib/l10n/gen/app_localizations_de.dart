// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'LibreVoice';

  @override
  String get tabKeypad => 'Telefon';

  @override
  String get tabRecents => 'Anrufliste';

  @override
  String get settings => 'Einstellungen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get delete => 'Löschen';

  @override
  String get close => 'Schließen';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get configure => 'Einrichten';

  @override
  String get show => 'Anzeigen';

  @override
  String get hide => 'Ausblenden';

  @override
  String get noAccount => 'Kein Konto eingerichtet';

  @override
  String get engineStartFailed => 'SIP-Modul konnte nicht gestartet werden';

  @override
  String get regRegistered => 'Registriert';

  @override
  String get regRegistering => 'Registrierung…';

  @override
  String get regFailed => 'Nicht registriert';

  @override
  String get regDisconnected => 'Getrennt';

  @override
  String regErrorAuth(int code) {
    return 'Benutzername oder Passwort falsch ($code)';
  }

  @override
  String get regErrorNotFound => 'Benutzer nicht gefunden (404)';

  @override
  String get regErrorTimeout => 'Der Server antwortet nicht (408)';

  @override
  String get regErrorConnection => 'Keine Verbindung zum Server';

  @override
  String regErrorOther(int code, String reason) {
    return '$code $reason';
  }

  @override
  String tlsRejected(String detail) {
    return 'Ungültiges Serverzertifikat: $detail';
  }

  @override
  String get tlsRejectedHint =>
      'Wenn dein Server ein eigenes oder selbstsigniertes Zertifikat verwendet, importiere seine Zertifizierungsstelle unter Einstellungen › Vertrauenswürdige Zertifikate.';

  @override
  String get dialHint => 'Nummer oder Durchwahl';

  @override
  String get dialDelete => 'Ziffer löschen';

  @override
  String get dialCall => 'Anrufen';

  @override
  String get errorCallInProgress => 'Es läuft bereits ein Anruf';

  @override
  String get errorMicPermission =>
      'Zum Telefonieren wird Zugriff auf das Mikrofon benötigt';

  @override
  String errorCallFailed(String detail) {
    return 'Anruf nicht möglich: $detail';
  }

  @override
  String get callEnded => 'Anruf beendet';

  @override
  String get callNotCompleted => 'Der Anruf konnte nicht hergestellt werden';

  @override
  String callEndedReason(String reason) {
    return 'Anruf beendet ($reason)';
  }

  @override
  String get callOnHold => 'Gehalten';

  @override
  String get callRemoteHold => 'Gehalten (Gegenseite)';

  @override
  String get callCalling => 'Wird angerufen…';

  @override
  String get callIncoming => 'Eingehender Anruf';

  @override
  String get callRinging => 'Klingelt…';

  @override
  String get callConnecting => 'Verbindung wird hergestellt…';

  @override
  String get callInProgress => 'Aktiv';

  @override
  String get audioEncrypted => 'Audio verschlüsselt (SRTP)';

  @override
  String get audioNotEncrypted => 'Audio unverschlüsselt';

  @override
  String get actionMute => 'Stumm';

  @override
  String get actionHold => 'Halten';

  @override
  String get actionKeypad => 'Tastatur';

  @override
  String get actionSpeaker => 'Lautsprecher';

  @override
  String get actionAudio => 'Audio';

  @override
  String get actionAnswer => 'Annehmen';

  @override
  String get actionReject => 'Ablehnen';

  @override
  String get actionHangup => 'Auflegen';

  @override
  String get audioRouteTitle => 'Audioausgabe';

  @override
  String get routeEarpiece => 'Telefon';

  @override
  String get routeSpeaker => 'Lautsprecher';

  @override
  String get routeBluetooth => 'Bluetooth';

  @override
  String get routeHeadset => 'Kabelgebundenes Headset';

  @override
  String get recentsEmpty => 'Noch keine Anrufe';

  @override
  String get recentsLocalOnly =>
      'Die Anrufliste wird nur auf diesem Gerät gespeichert.';

  @override
  String get clearHistory => 'Anrufliste löschen';

  @override
  String get clearHistoryTitle => 'Gesamte Anrufliste löschen?';

  @override
  String get clearHistoryBody =>
      'Alle Anrufe werden von diesem Gerät entfernt.';

  @override
  String get historyMissed => 'Verpasst';

  @override
  String get historyRejected => 'Abgelehnt';

  @override
  String get historyIncoming => 'Eingehend';

  @override
  String get historyOutgoing => 'Ausgehend';

  @override
  String get historyCancelled => 'Abgebrochen';

  @override
  String get historyNotAnswered => 'Nicht angenommen';

  @override
  String get historyEncrypted => 'Verschlüsselt';

  @override
  String get yesterday => 'Gestern';

  @override
  String get accountTitle => 'SIP-Konto';

  @override
  String get serverLabel => 'SIP-Domain oder -Server';

  @override
  String get serverHint => 'pbx.beispiel.de';

  @override
  String get serverTlsHelper => 'Bei TLS muss er zum Serverzertifikat passen';

  @override
  String get invalidServer => 'Ungültiger Server';

  @override
  String get userLabel => 'Benutzername / Durchwahl';

  @override
  String get invalidUser => 'Ungültiger Benutzername';

  @override
  String get passwordLabel => 'Passwort';

  @override
  String get passwordKeep => 'Leer lassen, um das aktuelle zu behalten';

  @override
  String get required => 'Erforderlich';

  @override
  String get displayNameLabel => 'Anzeigename (optional)';

  @override
  String get transportLabel => 'Transport';

  @override
  String get portLabel => 'Port (optional)';

  @override
  String get portHelper => 'Leer: Standard des Transports oder per DNS (SRV)';

  @override
  String get invalidPort => 'Ungültiger Port';

  @override
  String get srtpLabel => 'Audioverschlüsselung (SRTP)';

  @override
  String get srtpMandatory => 'Erforderlich';

  @override
  String get srtpOptional => 'Optional (falls der Server sie unterstützt)';

  @override
  String get srtpDisabled => 'Aus';

  @override
  String insecureTransportTitle(String transport) {
    return '$transport verschlüsselt die Signalisierung nicht';
  }

  @override
  String get insecureTransportBody =>
      'Benutzername, gewählte Nummern und Audioschlüssel werden unverschlüsselt übertragen. Verwende TLS, wenn dein Server es unterstützt.';

  @override
  String get advancedOptions => 'Erweiterte Optionen';

  @override
  String get authUserLabel => 'Authentifizierungsname';

  @override
  String get authUserHelper =>
      'Nur wenn abweichend vom Benutzernamen / der Durchwahl';

  @override
  String get proxyLabel => 'Ausgehender Proxy';

  @override
  String get proxyHint => 'proxy.beispiel.de:5060';

  @override
  String get stunLabel => 'STUN-Server';

  @override
  String get stunHint => 'stun.beispiel.de:3478';

  @override
  String get stunHelper => 'Hilft bei Audio hinter NAT';

  @override
  String get hostPortFormat => 'Format: Host oder Host:Port';

  @override
  String get saveAndConnect => 'Speichern und verbinden';

  @override
  String get logout => 'Abmelden (löscht das Passwort)';

  @override
  String get settingsAccount => 'SIP-Konto';

  @override
  String get settingsAccountNone => 'Nicht eingerichtet';

  @override
  String get settingsCertificates => 'Vertrauenswürdige Zertifikate';

  @override
  String settingsCertificatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count eigene Zertifikate',
      one: '1 eigenes Zertifikat',
      zero: 'Nur öffentliche Zertifizierungsstellen',
    );
    return '$_temp0';
  }

  @override
  String get settingsAudioDevices => 'Audiogeräte';

  @override
  String get settingsBackground => 'Anrufe im Hintergrund empfangen';

  @override
  String get settingsBackgroundSubtitle =>
      'Hält das Konto mit einer dauerhaften Benachrichtigung verbunden.';

  @override
  String get settingsLanguage => 'Sprache';

  @override
  String get languageSystem => 'Systemsprache';

  @override
  String get settingsLogs => 'Diagnoseprotokolle';

  @override
  String get settingsAbout => 'Über LibreVoice';

  @override
  String get aboutBody =>
      'Freies SIP-Softphone ohne Werbung und ohne Tracking. Lizenz MPL-2.0.';

  @override
  String get certTitle => 'Vertrauenswürdige Zertifikate';

  @override
  String get certExplain =>
      'Wenn dein Server ein eigenes oder selbstsigniertes Zertifikat verwendet, importiere seine Zertifizierungsstelle (.pem-, .crt- oder .cer-Datei). Die TLS-Prüfung bleibt aktiv: Nur dieses Zertifikat wird als vertrauenswürdig hinzugefügt.';

  @override
  String get certImport => 'Zertifikat importieren';

  @override
  String get certEmpty => 'Du hast noch keine Zertifikate importiert.';

  @override
  String get certInvalid => 'Die Datei enthält keine gültigen Zertifikate.';

  @override
  String certAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Zertifikate hinzugefügt',
      one: '1 Zertifikat hinzugefügt',
    );
    return '$_temp0';
  }

  @override
  String get certAlreadyTrusted => 'Dieses Zertifikat war bereits importiert.';

  @override
  String get certRemoveTitle => 'Dieses Zertifikat entfernen?';

  @override
  String get certRemoveBody =>
      'TLS-Verbindungen zu Servern, die davon abhängen, funktionieren dann nicht mehr.';

  @override
  String get certRemove => 'Entfernen';

  @override
  String certExpires(String date) {
    return 'Läuft ab am $date';
  }

  @override
  String certExpired(String date) {
    return 'Abgelaufen am $date';
  }

  @override
  String get certFingerprint => 'SHA-256-Fingerabdruck';

  @override
  String get audioInput => 'Mikrofon';

  @override
  String get audioOutput => 'Lautsprecher / Kopfhörer';

  @override
  String get audioSystemDefault => 'Systemstandard';

  @override
  String get logsTitle => 'SIP-Protokolle';

  @override
  String get logsCopyAll => 'Alles kopieren';

  @override
  String get logsCopied => 'Protokolle kopiert';

  @override
  String get actionTransfer => 'Weiterleiten';

  @override
  String get transferTitle => 'Anruf weiterleiten';

  @override
  String get transferHint => 'Durchwahl oder Nummer';

  @override
  String callTransferring(String number) {
    return 'Weiterleitung an $number…';
  }

  @override
  String callTransferred(String number) {
    return 'Weitergeleitet an $number';
  }

  @override
  String transferFailed(String reason) {
    return 'Weiterleitung fehlgeschlagen ($reason)';
  }

  @override
  String get tabContacts => 'Kontakte';

  @override
  String get contactsSearch => 'Kontakte suchen';

  @override
  String get contactsEmpty => 'Noch keine Kontakte';

  @override
  String get contactsNoResults => 'Keine Ergebnisse';

  @override
  String get contactsFavorites => 'Favoriten';

  @override
  String get contactsAll => 'Alle';

  @override
  String get contactAdd => 'Neuer Kontakt';

  @override
  String get contactEdit => 'Kontakt bearbeiten';

  @override
  String get contactName => 'Name';

  @override
  String get contactNumber => 'Nummer oder Durchwahl';

  @override
  String get contactAddNumber => 'Nummer hinzufügen';

  @override
  String get contactNameRequired => 'Namen eingeben';

  @override
  String get contactNumberRequired => 'Mindestens eine Nummer hinzufügen';

  @override
  String get contactDeleteTitle => 'Kontakt löschen?';

  @override
  String contactDeleteBody(String name) {
    return '$name wird aus LibreVoice gelöscht.';
  }

  @override
  String get contactFavoriteAdd => 'Zu Favoriten hinzufügen';

  @override
  String get contactFavoriteRemove => 'Aus Favoriten entfernen';

  @override
  String get contactAddToContacts => 'Zu Kontakten hinzufügen';

  @override
  String get contactFromDevice => 'Vom Gerät';

  @override
  String get contactsDeviceTitle => 'Gerätekontakte';

  @override
  String get contactsDeviceBody =>
      'Zeigt die Systemkontakte. Sie werden nur auf diesem Gerät gelesen und nie gesendet.';

  @override
  String get contactsDeviceAllow => 'Erlauben';

  @override
  String get contactsDeviceDenied =>
      'Keine Berechtigung zum Lesen der Kontakte. Aktiviere sie in den Systemeinstellungen.';

  @override
  String contactPickNumber(String name) {
    return '$name anrufen';
  }

  @override
  String get save => 'Speichern';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get actionHideKeypad => 'Tastatur ausblenden';

  @override
  String get settingsSectionAccount => 'Konto';

  @override
  String get settingsSectionCalls => 'Anrufe';

  @override
  String get settingsSectionGeneral => 'Allgemein';

  @override
  String get accountName => 'Kontoname';

  @override
  String get accountNameHint => 'Büro';

  @override
  String get accountsTitle => 'SIP-Konten';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Konten',
      one: '1 Konto',
      zero: 'Keines',
    );
    return '$_temp0';
  }

  @override
  String get accountAdd => 'Konto hinzufügen';

  @override
  String get accountEdit => 'Konto bearbeiten';

  @override
  String get accountDelete => 'Konto löschen';

  @override
  String get accountDeleteBody =>
      'Einstellungen und Passwort werden von diesem Gerät entfernt.';

  @override
  String get presenceOnline => 'Online';

  @override
  String get presenceAway => 'Abwesend';

  @override
  String get presenceOffline => 'Offline';

  @override
  String callVia(String name) {
    return 'Über $name';
  }

  @override
  String errorAccountOffline(String name) {
    return 'Das Konto $name ist nicht verbunden.';
  }

  @override
  String get accountsManage => 'Konten verwalten';

  @override
  String get dialPasteNoNumber => 'Die Zwischenablage enthält keine Nummer.';
}
