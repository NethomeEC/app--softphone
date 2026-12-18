import 'package:flutter/material.dart';

import '../core/softphone_controller.dart';
import 'account_screen.dart';
import 'call_view.dart';
import 'dialer.dart';
import 'logs_screen.dart';
import 'recents.dart';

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
    final error = await controller.dial(number);
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  void _selectTab(int i) {
    setState(() => _tab = i);
    if (i == 1) controller.markMissedSeen();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final call = controller.call;
        final showRecents = call == null && _tab == 1;
        return Scaffold(
          appBar: AppBar(
            title: const Text('LibreVoice'),
            actions: [
              if (showRecents && controller.history.isNotEmpty)
                IconButton(
                  tooltip: 'Borrar historial',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () => _confirmClear(context),
                ),
              IconButton(
                tooltip: 'Logs',
                icon: const Icon(Icons.article_outlined),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => LogsScreen(controller: controller))),
              ),
              IconButton(
                tooltip: 'Cuenta',
                icon: const Icon(Icons.manage_accounts_outlined),
                onPressed: () => _openAccount(context),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: call != null
                    ? CallView(controller: controller, call: call)
                    : Column(
                        children: [
                          _RegistrationBanner(
                            controller: controller,
                            onConfigure: () => _openAccount(context),
                          ),
                          Expanded(
                            child: showRecents
                                ? Recents(controller: controller, onCall: (n) => _dial(context, n))
                                : Dialer(
                                    enabled: controller.registration == RegistrationView.registered,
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
                    const NavigationDestination(icon: Icon(Icons.dialpad), label: 'Teclado'),
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: controller.unseenMissed > 0,
                        label: Text('${controller.unseenMissed}'),
                        child: const Icon(Icons.history),
                      ),
                      label: 'Recientes',
                    ),
                  ],
                ),
        );
      },
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Borrar todo el historial?'),
        content: const Text('Se eliminan todas las llamadas de este dispositivo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok ?? false) await controller.clearHistory();
  }

  void _openAccount(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => AccountScreen(controller: controller)));
  }
}

class _RegistrationBanner extends StatelessWidget {
  const _RegistrationBanner({required this.controller, required this.onConfigure});

  final SoftphoneController controller;
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final account = controller.account;

    if (controller.engineError != null) {
      return _banner(
        scheme.errorContainer,
        Icons.error_outline,
        'No se pudo iniciar el motor SIP',
        controller.engineError!,
      );
    }
    if (account == null) {
      return ListTile(
        leading: const Icon(Icons.info_outline),
        title: const Text('Sin cuenta configurada'),
        trailing: FilledButton(onPressed: onConfigure, child: const Text('Configurar')),
      );
    }

    final who = '${account.extension}@${account.host}';
    return switch (controller.registration) {
      RegistrationView.registered => _banner(
        scheme.primaryContainer,
        Icons.check_circle_outline,
        'Registrado',
        who,
      ),
      RegistrationView.registering => _banner(
        scheme.surfaceContainerHighest,
        Icons.sync,
        'Registrando…',
        who,
      ),
      RegistrationView.failed => _banner(
        scheme.errorContainer,
        Icons.error_outline,
        'Sin registro',
        [
          controller.registrationDetail,
          if (controller.tlsError != null) 'Certificado TLS rechazado: ${controller.tlsError}',
        ].where((s) => s.isNotEmpty).join('\n'),
        action: TextButton(
          onPressed: controller.refreshRegistration,
          child: const Text('Reintentar'),
        ),
      ),
      RegistrationView.none => _banner(
        scheme.surfaceContainerHighest,
        Icons.cloud_off,
        'Desconectado',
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
