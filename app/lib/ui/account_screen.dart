import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/account_store.dart';
import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';

final _hostRe = RegExp(r'^[A-Za-z0-9.-]+$|^\[[0-9A-Fa-f:.]+\]$');
final _hostPortRe = RegExp(r'^([A-Za-z0-9.-]+|\[[0-9A-Fa-f:.]+\])(:\d{1,5})?$');
final _userRe = RegExp(r'^[A-Za-z0-9_.+-]+$');

/// Alta o edición manual de una cuenta SIP ([accountId] null = cuenta nueva).
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.controller, this.accountId});

  final SoftphoneController controller;
  final String? accountId;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _accountName = TextEditingController();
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
    final current = widget.controller.accountById(widget.accountId);
    if (current != null) _fill(current);
  }

  AccountSettings? get _existing => widget.controller.accountById(widget.accountId);

  void _fill(AccountSettings s) {
    _accountName.text = s.name ?? '';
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
    for (final c in [_accountName, _host, _port, _ext, _secret, _name, _authUser, _proxy, _stun]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final secret = _secret.text.isNotEmpty ? _secret.text : _existing?.secret ?? '';
    await widget.controller.connect(
      AccountSettings(
        id: widget.accountId ?? '',
        name: _opt(_accountName),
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

  String? _optionalHostPort(AppLocalizations l, String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    final m = _hostPortRe.firstMatch(t);
    if (m == null) return l.hostPortFormat;
    final port = m.group(2);
    if (port != null) {
      final p = int.parse(port.substring(1));
      if (p == 0 || p > 65535) return l.invalidPort;
    }
    return null;
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final a = _existing;
    if (a == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${l.accountDelete}: ${a.label}'),
        content: Text(l.accountDeleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l.delete)),
        ],
      ),
    );
    if (!(ok ?? false)) return;
    await widget.controller.deleteAccount(a.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hasAccount = _existing != null;
    final scheme = Theme.of(context).colorScheme;
    final insecure = _transport != SipTransport.tls;
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: AppBar(title: Text(hasAccount ? l.accountEdit : l.accountAdd)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                TextFormField(
                  controller: _accountName,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l.accountName,
                    hintText: l.accountNameHint,
                    prefixIcon: const Icon(Icons.label_outline),
                  ),
                ),
                gap,
                TextFormField(
                  controller: _host,
                  decoration: InputDecoration(
                    labelText: l.serverLabel,
                    hintText: l.serverHint,
                    helperText: _transport == SipTransport.tls ? l.serverTlsHelper : null,
                  ),
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  validator: (v) => _hostRe.hasMatch(v?.trim() ?? '') ? null : l.invalidServer,
                ),
                gap,
                TextFormField(
                  controller: _ext,
                  decoration: InputDecoration(labelText: l.userLabel),
                  autocorrect: false,
                  validator: (v) => _userRe.hasMatch(v?.trim() ?? '') ? null : l.invalidUser,
                ),
                gap,
                TextFormField(
                  controller: _secret,
                  obscureText: !_showSecret,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: l.passwordLabel,
                    helperText: hasAccount ? l.passwordKeep : null,
                    suffixIcon: IconButton(
                      tooltip: _showSecret ? l.hide : l.show,
                      icon: Icon(_showSecret ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _showSecret = !_showSecret),
                    ),
                  ),
                  validator: (v) => (v?.isNotEmpty ?? false) || hasAccount ? null : l.required,
                ),
                gap,
                TextFormField(
                  controller: _name,
                  decoration: InputDecoration(labelText: l.displayNameLabel),
                ),
                const SizedBox(height: 20),
                Text(l.transportLabel, style: Theme.of(context).textTheme.labelLarge),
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
                gap,
                TextFormField(
                  controller: _port,
                  decoration: InputDecoration(
                    labelText: l.portLabel,
                    hintText: _transport == SipTransport.tls ? '5061' : '5060',
                    helperText: l.portHelper,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final p = int.tryParse(v);
                    return p != null && p > 0 && p < 65536 ? null : l.invalidPort;
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<SrtpPolicy>(
                  initialValue: _srtp,
                  decoration: InputDecoration(labelText: l.srtpLabel),
                  items: [
                    DropdownMenuItem(value: SrtpPolicy.mandatory, child: Text(l.srtpMandatory)),
                    DropdownMenuItem(value: SrtpPolicy.optional, child: Text(l.srtpOptional)),
                    DropdownMenuItem(value: SrtpPolicy.disabled, child: Text(l.srtpDisabled)),
                  ],
                  onChanged: (v) => setState(() => _srtp = v ?? _srtp),
                ),
                if (insecure)
                  Card(
                    color: scheme.tertiaryContainer,
                    margin: const EdgeInsets.only(top: 16),
                    child: ListTile(
                      leading: const Icon(Icons.warning_amber_rounded),
                      title: Text(l.insecureTransportTitle(_transport.name.toUpperCase())),
                      subtitle: Text(l.insecureTransportBody),
                    ),
                  ),
                const SizedBox(height: 8),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(l.advancedOptions),
                  initiallyExpanded: _advanced,
                  children: [
                    TextFormField(
                      controller: _authUser,
                      decoration: InputDecoration(
                        labelText: l.authUserLabel,
                        helperText: l.authUserHelper,
                      ),
                      autocorrect: false,
                      validator: (v) => (v?.trim().isEmpty ?? true) || _userRe.hasMatch(v!.trim())
                          ? null
                          : l.invalidUser,
                    ),
                    gap,
                    TextFormField(
                      controller: _proxy,
                      decoration: InputDecoration(labelText: l.proxyLabel, hintText: l.proxyHint),
                      autocorrect: false,
                      keyboardType: TextInputType.url,
                      validator: (v) => _optionalHostPort(l, v),
                    ),
                    gap,
                    TextFormField(
                      controller: _stun,
                      decoration: InputDecoration(
                        labelText: l.stunLabel,
                        hintText: l.stunHint,
                        helperText: l.stunHelper,
                      ),
                      autocorrect: false,
                      keyboardType: TextInputType.url,
                      validator: (v) => _optionalHostPort(l, v),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _save, child: Text(l.saveAndConnect)),
                if (hasAccount) ...[
                  // Acción destructiva, separada y en color de error.
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.logout),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                      side: BorderSide(color: Theme.of(context).colorScheme.error),
                    ),
                    onPressed: () => _confirmDelete(context),
                    label: Text(l.accountDelete),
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
