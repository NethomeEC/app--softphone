import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/contacts.dart';
import '../l10n/gen/app_localizations.dart';

const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];

/// Teclado numérico. Si [onCall] es null actúa sólo como teclado DTMF ([onKey]).
class Dialer extends StatefulWidget {
  const Dialer({super.key, this.onCall, this.onKey, this.enabled = true, this.contacts});

  final Future<void> Function(String number)? onCall;
  final void Function(String key)? onKey;
  final bool enabled;

  /// Si se da, sugiere contactos mientras se marca.
  final ContactBook? contacts;

  @override
  State<Dialer> createState() => _DialerState();
}

class _DialerState extends State<Dialer> {
  final _number = TextEditingController();

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _press(String key) {
    widget.onKey?.call(key);
    _number.text += key;
  }

  /// Hasta 3 contactos cuyo número contiene lo marcado (desde 2 cifras), con el número que
  /// coincide.
  List<(Contact, String)> _suggestions() {
    final book = widget.contacts;
    final digits = numberKey(_number.text);
    if (book == null || digits.length < 2) return const [];
    return [
      for (final c in book.search(digits, limit: 3))
        (
          c,
          c.numbers.firstWhere((n) => numberKey(n).contains(digits), orElse: () => c.numbers.first),
        ),
    ];
  }

  Future<void> _call() async {
    final n = _number.text.trim();
    if (n.isEmpty || widget.onCall == null) return;
    await widget.onCall!(n);
  }

  @override
  Widget build(BuildContext context) {
    final isCallDialer = widget.onCall != null;
    // Desplazable para que no desborde en ventanas bajas o teléfonos pequeños.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - 16).clamp(0, double.infinity),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextField(
                controller: _number,
                readOnly: !isCallDialer,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9*#+]'))],
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: isCallDialer ? AppLocalizations.of(context).dialHint : null,
                  suffixIcon: isCallDialer
                      ? IconButton(
                          tooltip: AppLocalizations.of(context).dialDelete,
                          icon: const Icon(Icons.backspace_outlined),
                          onPressed: () {
                            final t = _number.text;
                            if (t.isNotEmpty) _number.text = t.substring(0, t.length - 1);
                          },
                        )
                      : null,
                ),
                onSubmitted: (_) => _call(),
              ),
              if (widget.contacts != null)
                ListenableBuilder(
                  listenable: Listenable.merge([_number, widget.contacts]),
                  builder: (context, _) => Column(
                    children: [
                      for (final (c, n) in _suggestions())
                        ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          leading: CircleAvatar(radius: 16, child: Text(c.initials)),
                          title: Text(c.name, overflow: TextOverflow.ellipsis),
                          subtitle: Text(n),
                          trailing: const Icon(Icons.call_outlined),
                          onTap: widget.enabled
                              ? () {
                                  _number.text = n;
                                  _call();
                                }
                              : null,
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 2.0,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final k in _keys)
                    FilledButton.tonal(
                      onPressed: () => _press(k),
                      child: Text(k, style: Theme.of(context).textTheme.headlineSmall),
                    ),
                ],
              ),
              if (isCallDialer) ...[
                const SizedBox(height: 20),
                FloatingActionButton.large(
                  heroTag: 'call',
                  tooltip: AppLocalizations.of(context).dialCall,
                  backgroundColor: widget.enabled ? Colors.green : Theme.of(context).disabledColor,
                  foregroundColor: Colors.white,
                  onPressed: widget.enabled ? _call : null,
                  child: const Icon(Icons.call),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
