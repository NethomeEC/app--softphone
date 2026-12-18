import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/contacts.dart';
import '../l10n/gen/app_localizations.dart';
import 'theme.dart';

const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];

/// Separadores habituales al escribir o copiar un número: se quitan al pegarlo.
final _separators = RegExp(r'[\s().\-/\u00a0]');
final _dialable = RegExp(r'^\+?[0-9*#]*$');

/// Convierte texto pegado ("+593 (99) 123-4567", "tel:0991234567") en lo que se marca.
/// Devuelve null si no parece un número (letras, un "+" en medio, nada que marcar).
String? normalizeDialInput(String text) {
  var t = text.trim().replaceAll(_separators, '');
  if (t.toLowerCase().startsWith('tel:')) t = t.substring(4);
  if (t.isEmpty || !_dialable.hasMatch(t)) return null;
  return t;
}

/// Al escribir o pegar en el campo: quita separadores y rechaza lo que no sea un número.
class _DialInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) return newValue;
    final t = normalizeDialInput(newValue.text);
    if (t == null) return oldValue;
    if (t == newValue.text) return newValue;
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}

/// Teclas del teclado numérico (numpad) que no traen carácter con Bloq Num activo en todas las
/// plataformas.
final _numpad = {
  LogicalKeyboardKey.numpad0: '0',
  LogicalKeyboardKey.numpad1: '1',
  LogicalKeyboardKey.numpad2: '2',
  LogicalKeyboardKey.numpad3: '3',
  LogicalKeyboardKey.numpad4: '4',
  LogicalKeyboardKey.numpad5: '5',
  LogicalKeyboardKey.numpad6: '6',
  LogicalKeyboardKey.numpad7: '7',
  LogicalKeyboardKey.numpad8: '8',
  LogicalKeyboardKey.numpad9: '9',
  LogicalKeyboardKey.numpadMultiply: '*',
  LogicalKeyboardKey.numpadAdd: '+',
};

/// Teclado numérico. Si [onCall] es null actúa sólo como teclado DTMF ([onKey]).
///
/// También responde al teclado físico (fila de números y numpad), a Intro para llamar, a
/// Retroceso/Supr para borrar, a Esc para vaciar y a Cmd/Ctrl+V para pegar un número.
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
  final _keysFocus = FocusNode(debugLabel: 'dialer keys');
  final _fieldFocus = FocusNode(debugLabel: 'dialer number');

  bool get _isCallDialer => widget.onCall != null;

  @override
  void dispose() {
    _number.dispose();
    _keysFocus.dispose();
    _fieldFocus.dispose();
    super.dispose();
  }

  void _press(String key) {
    // "+" sólo como prefijo internacional y sólo al marcar (no es un tono DTMF).
    if (key == '+' && (!_isCallDialer || _number.text.isNotEmpty)) return;
    widget.onKey?.call(key);
    _number.text += key;
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final n = normalizeDialInput(data?.text ?? '');
    if (n == null) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).dialPasteNoNumber)));
      return;
    }
    _number.text = n;
  }

  /// Teclado físico. Con el campo del número enfocado, él se encarga de escribir y pegar; aquí
  /// sólo se atiende Intro (también la del numpad, que el campo no trata como "enviar").
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    final hw = HardwareKeyboard.instance;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (!_isCallDialer) return KeyEventResult.ignored;
      if (e is KeyDownEvent && widget.enabled) _call();
      return KeyEventResult.handled;
    }
    if (_fieldFocus.hasFocus) return KeyEventResult.ignored;
    final shortcut = hw.isMetaPressed || hw.isControlPressed;
    if (shortcut && key == LogicalKeyboardKey.keyV && _isCallDialer) {
      if (e is KeyDownEvent) _paste();
      return KeyEventResult.handled;
    }
    if (shortcut || hw.isAltPressed) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.backspace || key == LogicalKeyboardKey.delete) {
      if (!_isCallDialer) return KeyEventResult.ignored;
      _backspace();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && _isCallDialer && _number.text.isNotEmpty) {
      _number.clear();
      return KeyEventResult.handled;
    }
    final ch = _numpad[key] ?? e.character;
    if (ch != null && ch.length == 1 && '0123456789*#+'.contains(ch)) {
      _press(ch);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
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
        // Enfocado al aparecer (sin abrir el teclado en pantalla) y al tocar el marcador, para
        // que el teclado físico funcione sin hacer clic antes en el número.
        return Focus(
          focusNode: _keysFocus,
          autofocus: true,
          onKeyEvent: _onKey,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) {
              if (!_fieldFocus.hasFocus) _keysFocus.requestFocus();
            },
            child: Padding(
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
                            focusNode: _fieldFocus,
                            readOnly: !_isCallDialer,
                            textAlign: TextAlign.center,
                            style: compact ? text.headlineSmall : text.headlineMedium,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [_DialInputFormatter()],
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
                              trailing: Icon(
                                Icons.call_outlined,
                                color: CallColors.of(context).call,
                              ),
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
            ),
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
