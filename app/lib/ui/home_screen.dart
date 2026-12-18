import 'package:flutter/material.dart';

import '../core/softphone_controller.dart';
import 'account_screen.dart';
import 'call_view.dart';
import 'dialer.dart';
import 'logs_screen.dart';

/// Pantalla principal: estado de registro + marcador, o la llamada en curso.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller});

  final SoftphoneController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final call = controller.call;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Nethome Softphone'),
            actions: [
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
                            child: Dialer(
                              enabled: controller.registration == RegistrationView.registered,
                              onCall: (number) async {
                                final error = await controller.dial(number);
                                if (error != null && context.mounted) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(SnackBar(content: Text(error)));
                                }
                              },
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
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
