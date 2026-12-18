import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/app_settings.dart';
import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';
import 'account_screen.dart';
import 'audio_devices_screen.dart';
import 'certificates_screen.dart';
import 'logs_screen.dart';

bool get _isDesktop => !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final SoftphoneController controller;

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  Future<void> _pickLanguage(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final current = controller.settings.localeCode;
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l.settingsLanguage),
        children: [
          for (final entry in [MapEntry('', l.languageSystem), ...AppSettings.languages.entries])
            ListTile(
              title: Text(entry.value),
              trailing: (current ?? '') == entry.key ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(entry.key),
            ),
        ],
      ),
    );
    if (picked != null) await controller.settings.setLocale(picked.isEmpty ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([controller, controller.settings]),
      builder: (context, _) {
        final account = controller.account;
        final code = controller.settings.localeCode;
        return Scaffold(
          appBar: AppBar(title: Text(l.settings)),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                children: [
                  _Section(l.settingsSectionAccount),
                  ListTile(
                    leading: const Icon(Icons.manage_accounts_outlined),
                    title: Text(l.settingsAccount),
                    subtitle: Text(
                      account == null
                          ? l.settingsAccountNone
                          : '${account.extension}@${account.host}',
                    ),
                    onTap: () => _open(context, AccountScreen(controller: controller)),
                  ),
                  ListTile(
                    leading: const Icon(Icons.verified_user_outlined),
                    title: Text(l.settingsCertificates),
                    subtitle: Text(
                      l.settingsCertificatesCount(controller.trustedCertificates.length),
                    ),
                    onTap: () => _open(context, CertificatesScreen(controller: controller)),
                  ),
                  if (_isDesktop || controller.settings.backgroundSupported)
                    _Section(l.settingsSectionCalls),
                  if (_isDesktop)
                    ListTile(
                      leading: const Icon(Icons.headset_mic_outlined),
                      title: Text(l.settingsAudioDevices),
                      onTap: () => _open(context, AudioDevicesScreen(controller: controller)),
                    ),
                  if (controller.settings.backgroundSupported)
                    SwitchListTile(
                      secondary: const Icon(Icons.notifications_active_outlined),
                      title: Text(l.settingsBackground),
                      subtitle: Text(l.settingsBackgroundSubtitle),
                      value: controller.settings.background,
                      onChanged: controller.setBackground,
                    ),
                  if (controller.contacts.device.supported) ...[
                    _Section(l.tabContacts),
                    ListenableBuilder(
                      listenable: controller.contacts,
                      builder: (context, _) => SwitchListTile(
                        secondary: const Icon(Icons.contacts_outlined),
                        title: Text(l.contactsDeviceTitle),
                        subtitle: Text(l.contactsDeviceBody),
                        value: controller.contacts.deviceEnabled,
                        onChanged: (v) async {
                          final messenger = ScaffoldMessenger.of(context);
                          if (!await controller.contacts.setDeviceEnabled(v)) {
                            messenger.showSnackBar(SnackBar(content: Text(l.contactsDeviceDenied)));
                          }
                        },
                      ),
                    ),
                  ],
                  _Section(l.settingsSectionGeneral),
                  ListTile(
                    leading: const Icon(Icons.language),
                    title: Text(l.settingsLanguage),
                    subtitle: Text(
                      code == null ? l.languageSystem : AppSettings.languages[code] ?? code,
                    ),
                    onTap: () => _pickLanguage(context),
                  ),
                  ListTile(
                    leading: const Icon(Icons.article_outlined),
                    title: Text(l.settingsLogs),
                    onTap: () => _open(context, LogsScreen(controller: controller)),
                  ),
                  AboutListTile(
                    icon: const Icon(Icons.info_outline),
                    applicationName: l.appTitle,
                    applicationLegalese: l.aboutBody,
                    child: Text(l.settingsAbout),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Encabezado de una sección de ajustes.
class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}
