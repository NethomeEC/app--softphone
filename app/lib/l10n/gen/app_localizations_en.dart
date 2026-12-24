// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'LibreVoice';

  @override
  String get tabKeypad => 'Phone';

  @override
  String get tabRecents => 'Recents';

  @override
  String get settings => 'Settings';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get close => 'Close';

  @override
  String get retry => 'Retry';

  @override
  String get configure => 'Set up';

  @override
  String get show => 'Show';

  @override
  String get hide => 'Hide';

  @override
  String get noAccount => 'No account set up';

  @override
  String get engineStartFailed => 'Could not start the SIP engine';

  @override
  String get regRegistered => 'Registered';

  @override
  String get regRegistering => 'Registering…';

  @override
  String get regFailed => 'Not registered';

  @override
  String get regDisconnected => 'Disconnected';

  @override
  String regErrorAuth(int code) {
    return 'Wrong username or password ($code)';
  }

  @override
  String get regErrorNotFound => 'User not found (404)';

  @override
  String get regErrorTimeout => 'The server is not responding (408)';

  @override
  String get regErrorConnection => 'Could not connect to the server';

  @override
  String regErrorOther(int code, String reason) {
    return '$code $reason';
  }

  @override
  String tlsRejected(String detail) {
    return 'Invalid server certificate: $detail';
  }

  @override
  String get tlsRejectedHint =>
      'If your server uses its own or a self-signed certificate, import its CA in Settings › Trusted certificates.';

  @override
  String get dialHint => 'Number or extension';

  @override
  String get dialDelete => 'Delete digit';

  @override
  String get dialCall => 'Call';

  @override
  String get errorCallInProgress => 'A call is already in progress';

  @override
  String get errorMicPermission =>
      'Microphone permission is required to make calls';

  @override
  String errorCallFailed(String detail) {
    return 'Could not call: $detail';
  }

  @override
  String get callEnded => 'Call ended';

  @override
  String get callNotCompleted => 'The call could not be completed';

  @override
  String callEndedReason(String reason) {
    return 'Call ended ($reason)';
  }

  @override
  String get callOnHold => 'On hold';

  @override
  String get callRemoteHold => 'On hold (remote)';

  @override
  String get callCalling => 'Calling…';

  @override
  String get callIncoming => 'Incoming call';

  @override
  String get callRinging => 'Ringing…';

  @override
  String get callConnecting => 'Connecting…';

  @override
  String get callInProgress => 'In progress';

  @override
  String get audioEncrypted => 'Encrypted audio (SRTP)';

  @override
  String get audioNotEncrypted => 'Unencrypted audio';

  @override
  String get actionMute => 'Mute';

  @override
  String get actionHold => 'Hold';

  @override
  String get actionKeypad => 'Keypad';

  @override
  String get actionSpeaker => 'Speaker';

  @override
  String get actionAudio => 'Audio';

  @override
  String get actionAnswer => 'Answer';

  @override
  String get actionReject => 'Decline';

  @override
  String get actionHangup => 'Hang up';

  @override
  String get audioRouteTitle => 'Audio output';

  @override
  String get routeEarpiece => 'Phone';

  @override
  String get routeSpeaker => 'Speaker';

  @override
  String get routeBluetooth => 'Bluetooth';

  @override
  String get routeHeadset => 'Wired headset';

  @override
  String get recentsEmpty => 'No calls yet';

  @override
  String get recentsLocalOnly => 'Call history is stored only on this device.';

  @override
  String get clearHistory => 'Clear history';

  @override
  String get clearHistoryTitle => 'Clear all call history?';

  @override
  String get clearHistoryBody => 'All calls will be removed from this device.';

  @override
  String get historyMissed => 'Missed';

  @override
  String get historyRejected => 'Declined';

  @override
  String get historyIncoming => 'Incoming';

  @override
  String get historyOutgoing => 'Outgoing';

  @override
  String get historyCancelled => 'Cancelled';

  @override
  String get historyNotAnswered => 'Not answered';

  @override
  String get historyEncrypted => 'Encrypted';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get accountTitle => 'SIP account';

  @override
  String get serverLabel => 'SIP domain or server';

  @override
  String get serverHint => 'pbx.example.com';

  @override
  String get serverTlsHelper => 'With TLS it must match the server certificate';

  @override
  String get invalidServer => 'Invalid server';

  @override
  String get userLabel => 'Username / extension';

  @override
  String get invalidUser => 'Invalid username';

  @override
  String get passwordLabel => 'Password';

  @override
  String get passwordKeep => 'Leave empty to keep the current one';

  @override
  String get required => 'Required';

  @override
  String get displayNameLabel => 'Display name (optional)';

  @override
  String get transportLabel => 'Transport';

  @override
  String get portLabel => 'Port (optional)';

  @override
  String get portHelper =>
      'Empty: the transport default or the one from DNS (SRV)';

  @override
  String get invalidPort => 'Invalid port';

  @override
  String get srtpLabel => 'Audio encryption (SRTP)';

  @override
  String get srtpMandatory => 'Required';

  @override
  String get srtpOptional => 'Optional (if the server supports it)';

  @override
  String get srtpDisabled => 'Off';

  @override
  String insecureTransportTitle(String transport) {
    return '$transport does not encrypt signalling';
  }

  @override
  String get insecureTransportBody =>
      'Your username, dialled numbers and audio keys travel unencrypted. Use TLS if your server supports it.';

  @override
  String get advancedOptions => 'Advanced options';

  @override
  String get authUserLabel => 'Authentication username';

  @override
  String get authUserHelper =>
      'Only if different from the username / extension';

  @override
  String get proxyLabel => 'Outbound proxy';

  @override
  String get proxyHint => 'proxy.example.com:5060';

  @override
  String get stunLabel => 'STUN server';

  @override
  String get stunHint => 'stun.example.com:3478';

  @override
  String get stunHelper => 'Helps with audio behind NAT';

  @override
  String get hostPortFormat => 'Format: host or host:port';

  @override
  String get saveAndConnect => 'Save and connect';

  @override
  String get logout => 'Sign out (deletes the password)';

  @override
  String get settingsAccount => 'SIP account';

  @override
  String get settingsAccountNone => 'Not set up';

  @override
  String get settingsCertificates => 'Trusted certificates';

  @override
  String settingsCertificatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count custom certificates',
      one: '1 custom certificate',
      zero: 'Public authorities only',
    );
    return '$_temp0';
  }

  @override
  String get settingsAudioDevices => 'Audio devices';

  @override
  String get settingsBackground => 'Receive calls in the background';

  @override
  String get settingsBackgroundSubtitle =>
      'Keeps the account connected with a persistent notification.';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get settingsLogs => 'Diagnostic logs';

  @override
  String get settingsAbout => 'About LibreVoice';

  @override
  String get aboutBody =>
      'Free, ad-free and tracker-free SIP softphone. MPL-2.0 licence.';

  @override
  String get certTitle => 'Trusted certificates';

  @override
  String get certExplain =>
      'If your server uses its own or a self-signed certificate, import its CA (.pem, .crt or .cer file). TLS verification stays on: only that certificate is added to the trusted ones.';

  @override
  String get certImport => 'Import certificate';

  @override
  String get certEmpty => 'You have not imported any certificates.';

  @override
  String get certInvalid => 'The file does not contain valid certificates.';

  @override
  String certAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count certificates added',
      one: '1 certificate added',
    );
    return '$_temp0';
  }

  @override
  String get certAlreadyTrusted => 'That certificate was already imported.';

  @override
  String get certRemoveTitle => 'Remove this certificate?';

  @override
  String get certRemoveBody =>
      'TLS connections to servers that rely on it will stop working.';

  @override
  String get certRemove => 'Remove';

  @override
  String certExpires(String date) {
    return 'Expires on $date';
  }

  @override
  String certExpired(String date) {
    return 'Expired on $date';
  }

  @override
  String get certFingerprint => 'SHA-256 fingerprint';

  @override
  String get audioInput => 'Microphone';

  @override
  String get audioOutput => 'Speaker / headphones';

  @override
  String get audioSystemDefault => 'System default';

  @override
  String get logsTitle => 'SIP logs';

  @override
  String get logsCopyAll => 'Copy all';

  @override
  String get logsCopied => 'Logs copied';

  @override
  String get actionTransfer => 'Transfer';

  @override
  String get transferTitle => 'Transfer call';

  @override
  String get transferHint => 'Extension or number';

  @override
  String callTransferring(String number) {
    return 'Transferring to $number…';
  }

  @override
  String callTransferred(String number) {
    return 'Transferred to $number';
  }

  @override
  String transferFailed(String reason) {
    return 'Transfer failed ($reason)';
  }

  @override
  String get tabContacts => 'Contacts';

  @override
  String get contactsSearch => 'Search contacts';

  @override
  String get contactsEmpty => 'No contacts yet';

  @override
  String get contactsNoResults => 'No results';

  @override
  String get contactsFavorites => 'Favorites';

  @override
  String get contactsAll => 'All';

  @override
  String get contactAdd => 'New contact';

  @override
  String get contactEdit => 'Edit contact';

  @override
  String get contactName => 'Name';

  @override
  String get contactNumber => 'Number or extension';

  @override
  String get contactAddNumber => 'Add number';

  @override
  String get contactNameRequired => 'Enter a name';

  @override
  String get contactNumberRequired => 'Add at least one number';

  @override
  String get contactDeleteTitle => 'Delete contact?';

  @override
  String contactDeleteBody(String name) {
    return '$name will be deleted from LibreVoice.';
  }

  @override
  String get contactFavoriteAdd => 'Add to favorites';

  @override
  String get contactFavoriteRemove => 'Remove from favorites';

  @override
  String get contactAddToContacts => 'Add to contacts';

  @override
  String get contactFromDevice => 'From device';

  @override
  String get contactsDeviceTitle => 'Device contacts';

  @override
  String get contactsDeviceBody =>
      'Show your system contacts. They are read only on this device and never sent anywhere.';

  @override
  String get contactsDeviceAllow => 'Allow';

  @override
  String get contactsDeviceDenied =>
      'No permission to read contacts. Enable it in system settings.';

  @override
  String contactPickNumber(String name) {
    return 'Call $name';
  }

  @override
  String get save => 'Save';

  @override
  String get edit => 'Edit';

  @override
  String get actionHideKeypad => 'Hide keypad';

  @override
  String get settingsSectionAccount => 'Account';

  @override
  String get settingsSectionCalls => 'Calls';

  @override
  String get settingsSectionGeneral => 'General';

  @override
  String get accountName => 'Account name';

  @override
  String get accountNameHint => 'Office';

  @override
  String get accountsTitle => 'SIP accounts';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
      zero: 'None',
    );
    return '$_temp0';
  }

  @override
  String get accountAdd => 'Add account';

  @override
  String get accountEdit => 'Edit account';

  @override
  String get accountDelete => 'Delete account';

  @override
  String get accountDeleteBody =>
      'Its settings and password will be removed from this device.';

  @override
  String get presenceOnline => 'Online';

  @override
  String get presenceAway => 'Away';

  @override
  String get presenceOffline => 'Offline';

  @override
  String callVia(String name) {
    return 'Via $name';
  }

  @override
  String errorAccountOffline(String name) {
    return 'The account $name isn\'t connected.';
  }

  @override
  String get accountsManage => 'Manage accounts';

  @override
  String get dialPasteNoNumber => 'The clipboard does not contain a number.';
}
