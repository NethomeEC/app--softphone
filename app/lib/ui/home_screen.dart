import 'package:flutter/material.dart';

import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';
import 'account_screen.dart';
import 'call_view.dart';
import 'contacts_screen.dart';
import 'dialer.dart';
import 'recents.dart';
import 'settings_screen.dart';
import 'theme.dart';

/// Pantalla principal: marcador, recientes y contactos, o la llamada en curso.
///
/// En ventanas anchas (escritorio, tabletas en horizontal) usa navegación lateral y deja el
/// marcador siempre visible a la derecha.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final SoftphoneController controller;

  /// Ancho a partir del cual se usan dos paneles.
  static const wideBreakpoint = 840.0;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// 0 teclado, 1 recientes, 2 contactos.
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

  Widget _recentsBadge(IconData icon) => Badge(
    isLabelVisible: controller.unseenMissed > 0,
    label: Text('${controller.unseenMissed}'),
    child: Icon(icon),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final call = controller.call;
        if (call != null) {
          // La llamada ocupa toda la pantalla: sin barra superior ni navegación.
          return Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: CallView(controller: controller, call: call),
              ),
            ),
          );
        }
        final wide = MediaQuery.sizeOf(context).width >= HomeScreen.wideBreakpoint;
        // En dos paneles el teclado está siempre a la derecha: la lista muestra recientes o
        // contactos.
        final listTab = wide && _tab == 0 ? 1 : _tab;
        final showRecents = listTab == 1;

        Widget pane(int tab) => switch (tab) {
          1 => Recents(controller: controller, onCall: (n) => _dial(context, n)),
          2 => ContactsTab(book: controller.contacts, onCall: (n) => _dial(context, n)),
          _ => Dialer(
            enabled: controller.registration == RegistrationView.registered,
            contacts: controller.contacts,
            onCall: (n) => _dial(context, n),
          ),
        };

        final banner = RegistrationBanner(
          controller: controller,
          onConfigure: () => _open(context, AccountScreen(controller: controller)),
        );

        return Scaffold(
          appBar: AppBar(
            centerTitle: false,
            title: AccountStatusTitle(
              controller: controller,
              onTap: () => _open(context, AccountScreen(controller: controller)),
            ),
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
            child: wide
                ? Row(
                    children: [
                      NavigationRail(
                        selectedIndex: listTab == 2 ? 1 : 0,
                        onDestinationSelected: (i) => _selectTab(i == 0 ? 1 : 2),
                        labelType: NavigationRailLabelType.all,
                        destinations: [
                          NavigationRailDestination(
                            icon: _recentsBadge(Icons.history),
                            label: Text(l.tabRecents),
                          ),
                          NavigationRailDestination(
                            icon: const Icon(Icons.contacts_outlined),
                            selectedIcon: const Icon(Icons.contacts),
                            label: Text(l.tabContacts),
                          ),
                        ],
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: Column(
                          children: [
                            banner,
                            Expanded(child: pane(listTab)),
                          ],
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      SizedBox(width: 380, child: pane(0)),
                    ],
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        children: [
                          banner,
                          Expanded(child: pane(_tab)),
                        ],
                      ),
                    ),
                  ),
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: _selectTab,
                  destinations: [
                    NavigationDestination(icon: const Icon(Icons.dialpad), label: l.tabKeypad),
                    NavigationDestination(icon: _recentsBadge(Icons.history), label: l.tabRecents),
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

/// Título de la barra: la cuenta y su estado, con un punto de color. Tocarlo abre la cuenta.
class AccountStatusTitle extends StatelessWidget {
  const AccountStatusTitle({super.key, required this.controller, required this.onTap});

  final SoftphoneController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final account = controller.account;
    if (account == null) return Text(l.appTitle);
    final (color, status) = switch (controller.registration) {
      RegistrationView.registered => (CallColors.of(context).call, l.regRegistered),
      RegistrationView.registering => (const Color(0xFFE3A008), l.regRegistering),
      RegistrationView.failed => (scheme.error, l.regFailed),
      RegistrationView.none => (scheme.outline, l.regDisconnected),
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: status,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${account.extension}@${account.host}',
                    style: text.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(status, style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso de cuenta sin configurar, motor caído o registro fallido (con el motivo).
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

    // Registrado, conectando o sin conexión se ven en la barra superior; aquí sólo los fallos.
    return switch (controller.registration) {
      RegistrationView.failed => _banner(
        scheme.errorContainer,
        Icons.error_outline,
        l.regFailed,
        controller.tlsError != null
            ? '${l.tlsRejected(controller.tlsError!)}\n${l.tlsRejectedHint}'
            : failureText(l, controller.registrationCode, controller.registrationReason),
        action: TextButton(onPressed: controller.refreshRegistration, child: Text(l.retry)),
      ),
      _ => const SizedBox.shrink(),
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
