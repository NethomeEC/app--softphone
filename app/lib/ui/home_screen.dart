import 'package:flutter/material.dart';

import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';
import 'account_screen.dart';
import 'call_view.dart';
import 'contacts_screen.dart';
import 'dialer.dart';
import 'recents.dart';
import 'settings_screen.dart';

/// Pantalla principal: marcador o historial, o la llamada en curso.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final SoftphoneController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  SoftphoneController get controller => widget.controller;

  Future<void> _dial(BuildContext context, String number) async {
    final l = AppLocalizations.of(context);
    final error = await controller.dial(number);
    if (error == null || !context.mounted) return;
    final text = switch (error) {
      DialBusy() => l.errorCallInProgress,
      DialNoMicrophone() => l.errorMicPermission,
      DialFailed(:final detail) => l.errorCallFailed(detail),
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _selectTab(int i) {
    setState(() => _tab = i);
    if (i == 1) controller.markMissedSeen();
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final call = controller.call;
        final showRecents = call == null && _tab == 1;
        final showContacts = call == null && _tab == 2;
        return Scaffold(
          appBar: AppBar(
            title: Text(l.appTitle),
            actions: [
              if (showRecents && controller.history.isNotEmpty)
                IconButton(
                  tooltip: l.clearHistory,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () => _confirmClear(context),
                ),
              IconButton(
                tooltip: l.settings,
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => _open(context, SettingsScreen(controller: controller)),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: call != null
                    ? CallView(controller: controller, call: call)
                    : Column(
                        children: [
                          RegistrationBanner(
                            controller: controller,
                            onConfigure: () =>
                                _open(context, AccountScreen(controller: controller)),
                          ),
                          Expanded(
                            child: showRecents
                                ? Recents(controller: controller, onCall: (n) => _dial(context, n))
                                : showContacts
                                ? ContactsTab(
                                    book: controller.contacts,
                                    onCall: (n) => _dial(context, n),
                                  )
                                : Dialer(
                                    enabled: controller.registration == RegistrationView.registered,
                                    contacts: controller.contacts,
                                    onCall: (n) => _dial(context, n),
                                  ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          bottomNavigationBar: call != null
              ? null
              : NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: _selectTab,
                  destinations: [
                    NavigationDestination(icon: const Icon(Icons.dialpad), label: l.tabKeypad),
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: controller.unseenMissed > 0,
                        label: Text('${controller.unseenMissed}'),
                        child: const Icon(Icons.history),
                      ),
                      label: l.tabRecents,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.contacts_outlined),
                      selectedIcon: const Icon(Icons.contacts),
                      label: l.tabContacts,
                    ),
                  ],
                ),
        );
      },
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.clearHistoryTitle),
        content: Text(l.clearHistoryBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok ?? false) await controller.clearHistory();
  }
}

/// Estado del registro de la cuenta, con el motivo del fallo si lo hay.
class RegistrationBanner extends StatelessWidget {
  const RegistrationBanner({super.key, required this.controller, required this.onConfigure});

  final SoftphoneController controller;
  final VoidCallback onConfigure;

  static String failureText(AppLocalizations l, int code, String reason) => switch (code) {
    401 || 403 => l.regErrorAuth(code),
    404 => l.regErrorNotFound,
    408 => l.regErrorTimeout,
    0 => reason.isEmpty ? l.regErrorConnection : '${l.regErrorConnection} ($reason)',
    _ => l.regErrorOther(code, reason).trim(),
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final account = controller.account;

    if (controller.engineError != null) {
      return _banner(
        scheme.errorContainer,
        Icons.error_outline,
        l.engineStartFailed,
        controller.engineError!,
      );
    }
    if (account == null) {
      return ListTile(
        leading: const Icon(Icons.info_outline),
        title: Text(l.noAccount),
        trailing: FilledButton(onPressed: onConfigure, child: Text(l.configure)),
      );
    }

    final who = '${account.extension}@${account.host}';
    return switch (controller.registration) {
      RegistrationView.registered => _banner(
        scheme.primaryContainer,
        Icons.check_circle_outline,
        l.regRegistered,
        who,
      ),
      RegistrationView.registering => _banner(
        scheme.surfaceContainerHighest,
        Icons.sync,
        l.regRegistering,
        who,
      ),
      RegistrationView.failed => _banner(
        scheme.errorContainer,
        Icons.error_outline,
        l.regFailed,
        controller.tlsError != null
            ? '${l.tlsRejected(controller.tlsError!)}\n${l.tlsRejectedHint}'
            : failureText(l, controller.registrationCode, controller.registrationReason),
        action: TextButton(onPressed: controller.refreshRegistration, child: Text(l.retry)),
      ),
      RegistrationView.none => _banner(
        scheme.surfaceContainerHighest,
        Icons.cloud_off,
        l.regDisconnected,
        who,
      ),
    };
  }

  Widget _banner(Color color, IconData icon, String title, String subtitle, {Widget? action}) {
    return Card(
      color: color,
      margin: const EdgeInsets.all(12),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle.isEmpty ? null : Text(subtitle),
        trailing: action,
      ),
    );
  }
}
