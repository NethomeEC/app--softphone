import 'package:flutter/material.dart';

import '../core/account_store.dart';
import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';
import 'account_screen.dart';
import 'theme.dart';

/// Color y texto del estado de una cuenta: lo que eligió el usuario (ausente, desconectada) y,
/// si está conectada, cómo va el registro.
(Color, String) accountStatus(BuildContext context, SoftphoneController ctl, AccountSettings a) {
  final l = AppLocalizations.of(context);
  final scheme = Theme.of(context).colorScheme;
  switch (a.presence) {
    case AccountPresence.away:
      return (const Color(0xFFE3A008), l.presenceAway);
    case AccountPresence.offline:
      return (scheme.outline, l.presenceOffline);
    case AccountPresence.online:
      return switch (ctl.statusOf(a.id).registration) {
        RegistrationView.registered => (CallColors.of(context).call, l.presenceOnline),
        RegistrationView.registering => (scheme.primary, l.regRegistering),
        RegistrationView.failed => (scheme.error, l.regFailed),
        RegistrationView.none => (scheme.outline, l.regDisconnected),
      };
  }
}

/// Punto de color del estado.
class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.color, required this.label, this.size = 10});

  final Color color;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

MaterialPageRoute<void> _accountRoute(SoftphoneController ctl, String? id) => MaterialPageRoute(
  builder: (_) => AccountScreen(controller: ctl, accountId: id),
);

void openAccount(BuildContext context, SoftphoneController ctl, [String? id]) =>
    Navigator.of(context).push(_accountRoute(ctl, id));

/// Lista de cuentas: tocar una la edita.
class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key, required this.controller});

  final SoftphoneController controller;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(l.accountsTitle)),
        floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: Text(l.accountAdd),
          onPressed: () => openAccount(context, controller),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: controller.accounts.isEmpty
                ? Center(child: Text(l.noAccount))
                : ListView(
                    padding: const EdgeInsets.only(bottom: 88),
                    children: [
                      for (final a in controller.accounts)
                        Builder(
                          builder: (context) {
                            final (color, status) = accountStatus(context, controller, a);
                            final selected = a.id == controller.selectedId;
                            return ListTile(
                              leading: StatusDot(color: color, label: status, size: 12),
                              title: Text(a.label, overflow: TextOverflow.ellipsis),
                              subtitle: Text('${a.address} · $status'),
                              trailing: selected ? const Icon(Icons.check) : null,
                              onTap: () => openAccount(context, controller, a.id),
                            );
                          },
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Menú del título: cambiar de cuenta (la de las salientes) y conectarla, ponerla ausente o
/// desconectarla.
Future<void> showAccountSwitcher(BuildContext context, SoftphoneController ctl) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => ListenableBuilder(
        listenable: ctl,
        builder: (context, _) {
          final l = AppLocalizations.of(context);
          final selected = ctl.account;
          return SafeArea(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final a in ctl.accounts)
                      Builder(
                        builder: (context) {
                          final (color, status) = accountStatus(context, ctl, a);
                          return ListTile(
                            leading: StatusDot(color: color, label: status, size: 12),
                            title: Text(a.label, overflow: TextOverflow.ellipsis),
                            subtitle: Text(status),
                            trailing: a.id == ctl.selectedId ? const Icon(Icons.check) : null,
                            onTap: () => ctl.selectAccount(a.id),
                          );
                        },
                      ),
                    if (selected != null) ...[
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: SegmentedButton<AccountPresence>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: AccountPresence.online,
                              icon: const Icon(Icons.wifi),
                              label: Text(l.presenceOnline),
                            ),
                            ButtonSegment(
                              value: AccountPresence.away,
                              icon: const Icon(Icons.schedule),
                              label: Text(l.presenceAway),
                            ),
                            ButtonSegment(
                              value: AccountPresence.offline,
                              icon: const Icon(Icons.power_settings_new),
                              label: Text(l.presenceOffline),
                            ),
                          ],
                          selected: {selected.presence},
                          onSelectionChanged: (v) => ctl.setPresence(selected.id, v.first),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.edit_outlined),
                        title: Text(l.accountEdit),
                        onTap: () {
                          // El contexto de la hoja deja de valer al cerrarla.
                          final nav = Navigator.of(context)..pop();
                          nav.push(_accountRoute(ctl, selected.id));
                        },
                      ),
                    ],
                    ListTile(
                      leading: const Icon(Icons.add),
                      title: Text(l.accountAdd),
                      onTap: () {
                        final nav = Navigator.of(context)..pop();
                        nav.push(_accountRoute(ctl, null));
                      },
                    ),
                    if (ctl.accounts.length > 1)
                      ListTile(
                        leading: const Icon(Icons.manage_accounts_outlined),
                        title: Text(l.accountsManage),
                        onTap: () {
                          final nav = Navigator.of(context)..pop();
                          nav.push(
                            MaterialPageRoute(builder: (_) => AccountsScreen(controller: ctl)),
                          );
                        },
                      ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
