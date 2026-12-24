// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'LibreVoice';

  @override
  String get tabKeypad => 'Téléphone';

  @override
  String get tabRecents => 'Récents';

  @override
  String get settings => 'Réglages';

  @override
  String get cancel => 'Annuler';

  @override
  String get delete => 'Supprimer';

  @override
  String get close => 'Fermer';

  @override
  String get retry => 'Réessayer';

  @override
  String get configure => 'Configurer';

  @override
  String get show => 'Afficher';

  @override
  String get hide => 'Masquer';

  @override
  String get noAccount => 'Aucun compte configuré';

  @override
  String get engineStartFailed => 'Impossible de démarrer le moteur SIP';

  @override
  String get regRegistered => 'Enregistré';

  @override
  String get regRegistering => 'Enregistrement…';

  @override
  String get regFailed => 'Non enregistré';

  @override
  String get regDisconnected => 'Déconnecté';

  @override
  String regErrorAuth(int code) {
    return 'Identifiant ou mot de passe incorrect ($code)';
  }

  @override
  String get regErrorNotFound => 'Utilisateur introuvable (404)';

  @override
  String get regErrorTimeout => 'Le serveur ne répond pas (408)';

  @override
  String get regErrorConnection => 'Impossible de se connecter au serveur';

  @override
  String regErrorOther(int code, String reason) {
    return '$code $reason';
  }

  @override
  String tlsRejected(String detail) {
    return 'Certificat du serveur non valide : $detail';
  }

  @override
  String get tlsRejectedHint =>
      'Si votre serveur utilise son propre certificat ou un certificat auto-signé, importez son autorité (CA) dans Réglages › Certificats de confiance.';

  @override
  String get dialHint => 'Numéro ou poste';

  @override
  String get dialDelete => 'Effacer le chiffre';

  @override
  String get dialCall => 'Appeler';

  @override
  String get errorCallInProgress => 'Un appel est déjà en cours';

  @override
  String get errorMicPermission =>
      'L’accès au micro est nécessaire pour appeler';

  @override
  String errorCallFailed(String detail) {
    return 'Impossible d’appeler : $detail';
  }

  @override
  String get callEnded => 'Appel terminé';

  @override
  String get callNotCompleted => 'L\'appel n\'a pas pu aboutir';

  @override
  String callEndedReason(String reason) {
    return 'Appel terminé ($reason)';
  }

  @override
  String get callOnHold => 'En attente';

  @override
  String get callRemoteHold => 'En attente (distant)';

  @override
  String get callCalling => 'Appel en cours…';

  @override
  String get callIncoming => 'Appel entrant';

  @override
  String get callRinging => 'Sonnerie…';

  @override
  String get callConnecting => 'Connexion…';

  @override
  String get callInProgress => 'En cours';

  @override
  String get audioEncrypted => 'Audio chiffré (SRTP)';

  @override
  String get audioNotEncrypted => 'Audio non chiffré';

  @override
  String get actionMute => 'Muet';

  @override
  String get actionHold => 'Attente';

  @override
  String get actionKeypad => 'Clavier';

  @override
  String get actionSpeaker => 'Haut-parleur';

  @override
  String get actionAudio => 'Audio';

  @override
  String get actionAnswer => 'Répondre';

  @override
  String get actionReject => 'Refuser';

  @override
  String get actionHangup => 'Raccrocher';

  @override
  String get audioRouteTitle => 'Sortie audio';

  @override
  String get routeEarpiece => 'Téléphone';

  @override
  String get routeSpeaker => 'Haut-parleur';

  @override
  String get routeBluetooth => 'Bluetooth';

  @override
  String get routeHeadset => 'Casque filaire';

  @override
  String get recentsEmpty => 'Aucun appel pour l’instant';

  @override
  String get recentsLocalOnly =>
      'L’historique est conservé uniquement sur cet appareil.';

  @override
  String get clearHistory => 'Effacer l’historique';

  @override
  String get clearHistoryTitle => 'Effacer tout l’historique ?';

  @override
  String get clearHistoryBody =>
      'Tous les appels seront supprimés de cet appareil.';

  @override
  String get historyMissed => 'Manqué';

  @override
  String get historyRejected => 'Refusé';

  @override
  String get historyIncoming => 'Entrant';

  @override
  String get historyOutgoing => 'Sortant';

  @override
  String get historyCancelled => 'Annulé';

  @override
  String get historyNotAnswered => 'Sans réponse';

  @override
  String get historyEncrypted => 'Chiffré';

  @override
  String get yesterday => 'Hier';

  @override
  String get accountTitle => 'Compte SIP';

  @override
  String get serverLabel => 'Domaine ou serveur SIP';

  @override
  String get serverHint => 'pbx.exemple.com';

  @override
  String get serverTlsHelper =>
      'Avec TLS, il doit correspondre au certificat du serveur';

  @override
  String get invalidServer => 'Serveur non valide';

  @override
  String get userLabel => 'Identifiant / poste';

  @override
  String get invalidUser => 'Identifiant non valide';

  @override
  String get passwordLabel => 'Mot de passe';

  @override
  String get passwordKeep => 'Laissez vide pour conserver l’actuel';

  @override
  String get required => 'Obligatoire';

  @override
  String get displayNameLabel => 'Nom affiché (facultatif)';

  @override
  String get transportLabel => 'Transport';

  @override
  String get portLabel => 'Port (facultatif)';

  @override
  String get portHelper =>
      'Vide : celui du transport ou celui indiqué par le DNS (SRV)';

  @override
  String get invalidPort => 'Port non valide';

  @override
  String get srtpLabel => 'Chiffrement de l’audio (SRTP)';

  @override
  String get srtpMandatory => 'Obligatoire';

  @override
  String get srtpOptional => 'Facultatif (si le serveur le prend en charge)';

  @override
  String get srtpDisabled => 'Désactivé';

  @override
  String insecureTransportTitle(String transport) {
    return '$transport ne chiffre pas la signalisation';
  }

  @override
  String get insecureTransportBody =>
      'L’identifiant, les numéros composés et les clés audio circulent en clair. Utilisez TLS si votre serveur le permet.';

  @override
  String get advancedOptions => 'Options avancées';

  @override
  String get authUserLabel => 'Identifiant d’authentification';

  @override
  String get authUserHelper =>
      'Seulement s’il diffère de l’identifiant / du poste';

  @override
  String get proxyLabel => 'Proxy sortant';

  @override
  String get proxyHint => 'proxy.exemple.com:5060';

  @override
  String get stunLabel => 'Serveur STUN';

  @override
  String get stunHint => 'stun.exemple.com:3478';

  @override
  String get stunHelper => 'Aide pour l’audio derrière un NAT';

  @override
  String get hostPortFormat => 'Format : hôte ou hôte:port';

  @override
  String get saveAndConnect => 'Enregistrer et se connecter';

  @override
  String get logout => 'Se déconnecter (supprime le mot de passe)';

  @override
  String get settingsAccount => 'Compte SIP';

  @override
  String get settingsAccountNone => 'Non configuré';

  @override
  String get settingsCertificates => 'Certificats de confiance';

  @override
  String settingsCertificatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count certificats personnels',
      one: '1 certificat personnel',
      zero: 'Autorités publiques uniquement',
    );
    return '$_temp0';
  }

  @override
  String get settingsAudioDevices => 'Périphériques audio';

  @override
  String get settingsBackground => 'Recevoir les appels en arrière-plan';

  @override
  String get settingsBackgroundSubtitle =>
      'Garde le compte connecté avec une notification permanente.';

  @override
  String get settingsLanguage => 'Langue';

  @override
  String get languageSystem => 'Celle du système';

  @override
  String get settingsLogs => 'Journaux de diagnostic';

  @override
  String get settingsAbout => 'À propos de LibreVoice';

  @override
  String get aboutBody =>
      'Softphone SIP libre, sans publicité ni pistage. Licence MPL-2.0.';

  @override
  String get certTitle => 'Certificats de confiance';

  @override
  String get certExplain =>
      'Si votre serveur utilise son propre certificat ou un certificat auto-signé, importez son autorité (fichier .pem, .crt ou .cer). La vérification TLS reste active : seul ce certificat est ajouté à ceux de confiance.';

  @override
  String get certImport => 'Importer un certificat';

  @override
  String get certEmpty => 'Vous n’avez importé aucun certificat.';

  @override
  String get certInvalid => 'Le fichier ne contient aucun certificat valide.';

  @override
  String certAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count certificats ajoutés',
      one: '1 certificat ajouté',
    );
    return '$_temp0';
  }

  @override
  String get certAlreadyTrusted => 'Ce certificat était déjà importé.';

  @override
  String get certRemoveTitle => 'Retirer ce certificat ?';

  @override
  String get certRemoveBody =>
      'Les connexions TLS aux serveurs qui en dépendent cesseront de fonctionner.';

  @override
  String get certRemove => 'Retirer';

  @override
  String certExpires(String date) {
    return 'Expire le $date';
  }

  @override
  String certExpired(String date) {
    return 'Expiré le $date';
  }

  @override
  String get certFingerprint => 'Empreinte SHA-256';

  @override
  String get audioInput => 'Micro';

  @override
  String get audioOutput => 'Haut-parleur / casque';

  @override
  String get audioSystemDefault => 'Par défaut du système';

  @override
  String get logsTitle => 'Journaux SIP';

  @override
  String get logsCopyAll => 'Tout copier';

  @override
  String get logsCopied => 'Journaux copiés';

  @override
  String get actionTransfer => 'Transférer';

  @override
  String get transferTitle => 'Transférer l\'appel';

  @override
  String get transferHint => 'Poste ou numéro';

  @override
  String callTransferring(String number) {
    return 'Transfert vers $number…';
  }

  @override
  String callTransferred(String number) {
    return 'Transféré vers $number';
  }

  @override
  String transferFailed(String reason) {
    return 'Échec du transfert ($reason)';
  }

  @override
  String get tabContacts => 'Contacts';

  @override
  String get contactsSearch => 'Rechercher des contacts';

  @override
  String get contactsEmpty => 'Aucun contact pour l\'instant';

  @override
  String get contactsNoResults => 'Aucun résultat';

  @override
  String get contactsFavorites => 'Favoris';

  @override
  String get contactsAll => 'Tous';

  @override
  String get contactAdd => 'Nouveau contact';

  @override
  String get contactEdit => 'Modifier le contact';

  @override
  String get contactName => 'Nom';

  @override
  String get contactNumber => 'Numéro ou poste';

  @override
  String get contactAddNumber => 'Ajouter un numéro';

  @override
  String get contactNameRequired => 'Saisissez un nom';

  @override
  String get contactNumberRequired => 'Ajoutez au moins un numéro';

  @override
  String get contactDeleteTitle => 'Supprimer le contact ?';

  @override
  String contactDeleteBody(String name) {
    return '$name sera supprimé de LibreVoice.';
  }

  @override
  String get contactFavoriteAdd => 'Ajouter aux favoris';

  @override
  String get contactFavoriteRemove => 'Retirer des favoris';

  @override
  String get contactAddToContacts => 'Ajouter aux contacts';

  @override
  String get contactFromDevice => 'De l\'appareil';

  @override
  String get contactsDeviceTitle => 'Contacts de l\'appareil';

  @override
  String get contactsDeviceBody =>
      'Affiche les contacts du système. Ils sont lus uniquement sur cet appareil et ne sont jamais envoyés ailleurs.';

  @override
  String get contactsDeviceAllow => 'Autoriser';

  @override
  String get contactsDeviceDenied =>
      'Pas d\'autorisation pour lire les contacts. Activez-la dans les réglages du système.';

  @override
  String contactPickNumber(String name) {
    return 'Appeler $name';
  }

  @override
  String get save => 'Enregistrer';

  @override
  String get edit => 'Modifier';

  @override
  String get actionHideKeypad => 'Masquer le clavier';

  @override
  String get settingsSectionAccount => 'Compte';

  @override
  String get settingsSectionCalls => 'Appels';

  @override
  String get settingsSectionGeneral => 'Général';

  @override
  String get accountName => 'Nom du compte';

  @override
  String get accountNameHint => 'Bureau';

  @override
  String get accountsTitle => 'Comptes SIP';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comptes',
      one: '1 compte',
      zero: 'Aucun',
    );
    return '$_temp0';
  }

  @override
  String get accountAdd => 'Ajouter un compte';

  @override
  String get accountEdit => 'Modifier le compte';

  @override
  String get accountDelete => 'Supprimer le compte';

  @override
  String get accountDeleteBody =>
      'Ses réglages et son mot de passe seront effacés de cet appareil.';

  @override
  String get presenceOnline => 'Connecté';

  @override
  String get presenceAway => 'Absent';

  @override
  String get presenceOffline => 'Déconnecté';

  @override
  String callVia(String name) {
    return 'Via $name';
  }

  @override
  String errorAccountOffline(String name) {
    return 'Le compte $name n\'est pas connecté.';
  }

  @override
  String get accountsManage => 'Gérer les comptes';

  @override
  String get dialPasteNoNumber =>
      'Le presse-papiers ne contient pas de numéro.';
}
