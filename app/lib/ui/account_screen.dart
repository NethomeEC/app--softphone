import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/account_store.dart';
import '../core/softphone_controller.dart';

/// Configuración manual de la cuenta SIP (v1). Sólo TLS.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.controller});

  final SoftphoneController controller;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _host = TextEditingController();
  final _port = TextEditingController(text: '5061');
  final _ext = TextEditingController();
  final _secret = TextEditingController();
  final _name = TextEditingController();
  bool _showSecret = false;

  @override
  void initState() {
    super.initState();
    final current = widget.controller.account;
    if (current != null) {
      _fill(current);
    } else {
      widget.controller.store.loadDraft().then((d) {
        if (d != null && mounted) setState(() => _fill(d));
      });
    }
  }

  void _fill(AccountSettings s) {
    _host.text = s.host;
    _port.text = s.port.toString();
    _ext.text = s.extension;
    _name.text = s.displayName ?? '';
    // El secret no se muestra: si se deja vacío se conserva el actual.
  }

  @override
  void dispose() {
    for (final c in [_host, _port, _ext, _secret, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final secret = _secret.text.isNotEmpty ? _secret.text : widget.controller.account?.secret ?? '';
    await widget.controller.connect(
      AccountSettings(
        host: _host.text.trim(),
        port: int.parse(_port.text.trim()),
        extension: _ext.text.trim(),
        secret: secret,
        displayName: _name.text.trim().isEmpty ? null : _name.text.trim(),
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final hasAccount = widget.controller.account != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta SIP')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                TextFormField(
                  controller: _host,
                  decoration: const InputDecoration(
                    labelText: 'Servidor (FreePBX)',
                    hintText: 'pbx.ejemplo.com',
                    helperText: 'Debe coincidir con el certificado TLS del servidor',
                  ),
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  validator: (v) =>
                      RegExp(r'^[A-Za-z0-9.-]+$|^\[[0-9A-Fa-f:.]+\]$').hasMatch(v?.trim() ?? '')
                      ? null
                      : 'Host inválido',
                ),
                TextFormField(
                  controller: _port,
                  decoration: const InputDecoration(labelText: 'Puerto TLS'),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    final p = int.tryParse(v ?? '');
                    return p != null && p > 0 && p < 65536 ? null : 'Puerto inválido';
                  },
                ),
                TextFormField(
                  controller: _ext,
                  decoration: const InputDecoration(labelText: 'Extensión'),
                  autocorrect: false,
                  validator: (v) => RegExp(r'^[A-Za-z0-9_.+-]+$').hasMatch(v?.trim() ?? '')
                      ? null
                      : 'Extensión inválida',
                ),
                TextFormField(
                  controller: _secret,
                  obscureText: !_showSecret,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Secret',
                    helperText: hasAccount ? 'Déjalo vacío para mantener el actual' : null,
                    suffixIcon: IconButton(
                      icon: Icon(_showSecret ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _showSecret = !_showSecret),
                    ),
                  ),
                  validator: (v) => (v?.isNotEmpty ?? false) || hasAccount ? null : 'Requerido',
                ),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Nombre visible (opcional)'),
                ),
                const SizedBox(height: 8),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.lock_outline),
                  title: Text('TLS + SRTP obligatorios'),
                  subtitle: Text('La señalización va cifrada por TLS y el audio por SRTP.'),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _save, child: const Text('Guardar y conectar')),
                if (hasAccount) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () async {
                      await widget.controller.logout();
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: const Text('Cerrar sesión (borra el secret)'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
