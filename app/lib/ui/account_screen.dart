import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/account_store.dart';
import '../core/softphone_controller.dart';

final _hostRe = RegExp(r'^[A-Za-z0-9.-]+$|^\[[0-9A-Fa-f:.]+\]$');
final _hostPortRe = RegExp(r'^([A-Za-z0-9.-]+|\[[0-9A-Fa-f:.]+\])(:\d{1,5})?$');
final _userRe = RegExp(r'^[A-Za-z0-9_.+-]+$');

/// Configuración manual de la cuenta SIP.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.controller});

  final SoftphoneController controller;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _host = TextEditingController();
  final _port = TextEditingController();
  final _ext = TextEditingController();
  final _secret = TextEditingController();
  final _name = TextEditingController();
  final _authUser = TextEditingController();
  final _proxy = TextEditingController();
  final _stun = TextEditingController();
  SipTransport _transport = SipTransport.tls;
  SrtpPolicy _srtp = SrtpPolicy.mandatory;
  bool _showSecret = false;
  bool _advanced = false;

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
    _port.text = s.port == 0 ? '' : s.port.toString();
    _ext.text = s.extension;
    _name.text = s.displayName ?? '';
    _authUser.text = s.authUser ?? '';
    _proxy.text = s.outboundProxy ?? '';
    _stun.text = s.stunServer ?? '';
    _transport = s.transport;
    _srtp = s.srtp;
    _advanced = [s.authUser, s.outboundProxy, s.stunServer].any((v) => v?.isNotEmpty ?? false);
    // La contraseña no se muestra: si se deja vacía se conserva la actual.
  }

  @override
  void dispose() {
    for (final c in [_host, _port, _ext, _secret, _name, _authUser, _proxy, _stun]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final secret = _secret.text.isNotEmpty ? _secret.text : widget.controller.account?.secret ?? '';
    await widget.controller.connect(
      AccountSettings(
        host: _host.text.trim(),
        port: int.tryParse(_port.text.trim()) ?? 0,
        transport: _transport,
        extension: _ext.text.trim(),
        secret: secret,
        authUser: _opt(_authUser),
        displayName: _opt(_name),
        outboundProxy: _opt(_proxy),
        srtp: _srtp,
        stunServer: _opt(_stun),
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final hasAccount = widget.controller.account != null;
    final scheme = Theme.of(context).colorScheme;
    final insecure = _transport != SipTransport.tls;
    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta SIP')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                TextFormField(
                  controller: _host,
                  decoration: InputDecoration(
                    labelText: 'Dominio o servidor SIP',
                    hintText: 'pbx.ejemplo.com',
                    helperText: _transport == SipTransport.tls
                        ? 'Con TLS debe coincidir con el certificado del servidor'
                        : null,
                  ),
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  validator: (v) => _hostRe.hasMatch(v?.trim() ?? '') ? null : 'Servidor inválido',
                ),
                TextFormField(
                  controller: _ext,
                  decoration: const InputDecoration(labelText: 'Usuario / extensión'),
                  autocorrect: false,
                  validator: (v) => _userRe.hasMatch(v?.trim() ?? '') ? null : 'Usuario inválido',
                ),
                TextFormField(
                  controller: _secret,
                  obscureText: !_showSecret,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    helperText: hasAccount ? 'Déjala vacía para mantener la actual' : null,
                    suffixIcon: IconButton(
                      tooltip: _showSecret ? 'Ocultar' : 'Mostrar',
                      icon: Icon(_showSecret ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _showSecret = !_showSecret),
                    ),
                  ),
                  validator: (v) => (v?.isNotEmpty ?? false) || hasAccount ? null : 'Requerida',
                ),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Nombre visible (opcional)'),
                ),
                const SizedBox(height: 20),
                Text('Transporte', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                SegmentedButton<SipTransport>(
                  segments: const [
                    ButtonSegment(value: SipTransport.udp, label: Text('UDP')),
                    ButtonSegment(value: SipTransport.tcp, label: Text('TCP')),
                    ButtonSegment(
                      value: SipTransport.tls,
                      label: Text('TLS'),
                      icon: Icon(Icons.lock_outline),
                    ),
                  ],
                  selected: {_transport},
                  onSelectionChanged: (sel) => setState(() {
                    _transport = sel.first;
                    _srtp = defaultSrtpFor(_transport);
                  }),
                ),
                TextFormField(
                  controller: _port,
                  decoration: InputDecoration(
                    labelText: 'Puerto (opcional)',
                    hintText: _transport == SipTransport.tls ? '5061' : '5060',
                    helperText: 'Vacío: el del transporte o el que indique el DNS (SRV)',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final p = int.tryParse(v);
                    return p != null && p > 0 && p < 65536 ? null : 'Puerto inválido';
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<SrtpPolicy>(
                  initialValue: _srtp,
                  decoration: const InputDecoration(labelText: 'Cifrado del audio (SRTP)'),
                  items: const [
                    DropdownMenuItem(value: SrtpPolicy.mandatory, child: Text('Obligatorio')),
                    DropdownMenuItem(
                      value: SrtpPolicy.optional,
                      child: Text('Opcional (si el servidor lo admite)'),
                    ),
                    DropdownMenuItem(value: SrtpPolicy.disabled, child: Text('Desactivado')),
                  ],
                  onChanged: (v) => setState(() => _srtp = v ?? _srtp),
                ),
                if (insecure)
                  Card(
                    color: scheme.tertiaryContainer,
                    margin: const EdgeInsets.only(top: 16),
                    child: ListTile(
                      leading: const Icon(Icons.warning_amber_rounded),
                      title: Text('${_transport.name.toUpperCase()} no cifra la señalización'),
                      subtitle: const Text(
                        'Usuario, números marcados y claves del audio viajan sin cifrar. '
                        'Usa TLS si tu servidor lo permite.',
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Opciones avanzadas'),
                  initiallyExpanded: _advanced,
                  children: [
                    TextFormField(
                      controller: _authUser,
                      decoration: const InputDecoration(
                        labelText: 'Usuario de autenticación',
                        helperText: 'Sólo si es distinto del usuario / extensión',
                      ),
                      autocorrect: false,
                      validator: (v) => (v?.trim().isEmpty ?? true) || _userRe.hasMatch(v!.trim())
                          ? null
                          : 'Usuario inválido',
                    ),
                    TextFormField(
                      controller: _proxy,
                      decoration: const InputDecoration(
                        labelText: 'Proxy de salida',
                        hintText: 'proxy.ejemplo.com:5060',
                      ),
                      autocorrect: false,
                      keyboardType: TextInputType.url,
                      validator: _optionalHostPort,
                    ),
                    TextFormField(
                      controller: _stun,
                      decoration: const InputDecoration(
                        labelText: 'Servidor STUN',
                        hintText: 'stun.ejemplo.com:3478',
                        helperText: 'Ayuda con el audio detrás de NAT',
                      ),
                      autocorrect: false,
                      keyboardType: TextInputType.url,
                      validator: _optionalHostPort,
                    ),
                    const SizedBox(height: 8),
                  ],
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
                    child: const Text('Cerrar sesión (borra la contraseña)'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String? _optionalHostPort(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    final m = _hostPortRe.firstMatch(t);
    if (m == null) return 'Formato: host o host:puerto';
    final port = m.group(2);
    if (port != null) {
      final p = int.parse(port.substring(1));
      if (p == 0 || p > 65535) return 'Puerto inválido';
    }
    return null;
  }
}
