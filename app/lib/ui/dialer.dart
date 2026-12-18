import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/contacts.dart';
import '../l10n/gen/app_localizations.dart';
import 'theme.dart';

const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];

/// Teclado numérico. Si [onCall] es null actúa sólo como teclado DTMF ([onKey]).
///
/// Las teclas se ajustan a la altura disponible para que el botón de llamar se vea siempre,
/// también en ventanas bajas de escritorio.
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

  bool get _isCallDialer => widget.onCall != null;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _press(String key) {
    widget.onKey?.call(key);
    _number.text += key;
  }

  void _backspace() {
    final t = _number.text;
    if (t.isNotEmpty) _number.text = t.substring(0, t.length - 1);
  }

  Future<void> _call() async {
    final n = _number.text.trim();
    if (n.isEmpty || widget.onCall == null) return;
    await widget.onCall!(n);
  }

  /// Contactos cuyo número contiene lo marcado (desde 2 cifras), con el número que coincide.
  List<(Contact, String)> _suggestions(int max) {
    final book = widget.contacts;
    final digits = numberKey(_number.text);
    if (book == null || digits.length < 2 || max <= 0) return const [];
    return [
      for (final c in book.search(digits, limit: max))
        (
          c,
          c.numbers.firstWhere((n) => numberKey(n).contains(digits), orElse: () => c.numbers.first),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final compact = h < 560;
        final maxSuggestions = !_isCallDialer ? 0 : (h < 480 ? 1 : (h < 640 ? 2 : 3));
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: compact ? 4 : 12),
          child: Column(
            children: [
              // Número: centrado de verdad (el botón de borrar no lo desplaza).
              SizedBox(
                height: compact ? 48 : 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 48),
                      child: TextField(
                        controller: _number,
                        readOnly: !_isCallDialer,
                        textAlign: TextAlign.center,
                        style: compact ? text.headlineSmall : text.headlineMedium,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9*#+]'))],
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          // La ayuda, más pequeña que un número, para no confundirse con él.
                          hintText: _isCallDialer ? l.dialHint : null,
                          hintStyle: text.titleMedium?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        onSubmitted: (_) => _call(),
                      ),
                    ),
                    if (_isCallDialer)
                      Align(
                        alignment: Alignment.centerRight,
                        child: ListenableBuilder(
                          listenable: _number,
                          builder: (context, _) => _number.text.isEmpty
                              ? const SizedBox.shrink()
                              : GestureDetector(
                                  onLongPress: _number.clear,
                                  child: IconButton(
                                    tooltip: l.dialDelete,
                                    icon: const Icon(Icons.backspace_outlined),
                                    onPressed: _backspace,
                                  ),
                                ),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.contacts != null)
                ListenableBuilder(
                  listenable: Listenable.merge([_number, widget.contacts]),
                  builder: (context, _) => Column(
                    children: [
                      for (final (c, n) in _suggestions(maxSuggestions))
                        ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          leading: InitialsAvatar(name: c.name, radius: 16),
                          title: Text(c.name, overflow: TextOverflow.ellipsis),
                          subtitle: Text(n),
                          trailing: Icon(Icons.call_outlined, color: CallColors.of(context).call),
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
              SizedBox(height: compact ? 4 : 8),
              Expanded(
                child: _Keypad(
                  onKey: _press,
                  // "+" (mantener el 0) sólo al marcar: no es un tono DTMF.
                  onLongZero: _isCallDialer ? () => _press('+') : null,
                  compact: compact,
                ),
              ),
              if (_isCallDialer) ...[
                SizedBox(height: compact ? 8 : 16),
                CallActionButton(
                  icon: Icons.call,
                  label: l.dialCall,
                  showLabel: false,
                  size: compact ? 60 : 72,
                  onPressed: widget.enabled ? _call : null,
                ),
                SizedBox(height: compact ? 4 : 8),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Las 12 teclas, del tamaño que permita el espacio (máx. 360 de ancho).
class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey, required this.compact, this.onLongZero});

  final void Function(String key) onKey;
  final bool compact;

  /// Mantener pulsado el 0 escribe "+" (prefijo internacional), como en el teléfono del sistema.
  final VoidCallback? onLongZero;

  @override
  Widget build(BuildContext context) {
    final style = compact
        ? Theme.of(context).textTheme.titleLarge
        : Theme.of(context).textTheme.headlineSmall;
    return LayoutBuilder(
      builder: (context, c) {
        final gap = compact ? 8.0 : 12.0;
        final width = c.maxWidth.clamp(0.0, 360.0);
        final keyW = (width - 2 * gap) / 3;
        final keyH = ((c.maxHeight - 3 * gap) / 4).clamp(24.0, 72.0);
        return Center(
          child: SizedBox(
            width: width,
            height: keyH * 4 + gap * 3,
            child: GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: gap,
              crossAxisSpacing: gap,
              childAspectRatio: keyW / keyH,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                for (final k in _keys)
                  FilledButton.tonal(
                    onPressed: () => onKey(k),
                    onLongPress: k == '0' ? onLongZero : null,
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      // Teclas neutras: el color se reserva para llamar y colgar.
                      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                    ),
                    child: k == '0' && onLongZero != null
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(k, style: style),
                              Text(
                                '+',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  height: 1,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          )
                        : Text(k, style: style),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
