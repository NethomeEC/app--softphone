import 'package:flutter/material.dart';

/// Colores de la marca (los del icono: azul #3B86FF→#0A3FD0 y acento menta #7CF0D4).
const brandBlue = Color(0xFF1A5AE8);
const brandMint = Color(0xFF7CF0D4);

/// Colores de las acciones de llamada. Contraste del icono blanco ≥ 4:1 (WCAG pide 3:1 en
/// gráficos).
@immutable
class CallColors extends ThemeExtension<CallColors> {
  const CallColors({
    required this.call,
    required this.onCall,
    required this.hangup,
    required this.onHangup,
  });

  /// Llamar / contestar: verde azulado que combina con el acento menta.
  final Color call;
  final Color onCall;

  /// Colgar / rechazar.
  final Color hangup;
  final Color onHangup;

  static const standard = CallColors(
    call: Color(0xFF0B7F62),
    onCall: Colors.white,
    hangup: Color(0xFFD12C22),
    onHangup: Colors.white,
  );

  static CallColors of(BuildContext context) =>
      Theme.of(context).extension<CallColors>() ?? standard;

  @override
  CallColors copyWith({Color? call, Color? onCall, Color? hangup, Color? onHangup}) => CallColors(
    call: call ?? this.call,
    onCall: onCall ?? this.onCall,
    hangup: hangup ?? this.hangup,
    onHangup: onHangup ?? this.onHangup,
  );

  @override
  CallColors lerp(CallColors? other, double t) {
    if (other == null) return this;
    return CallColors(
      call: Color.lerp(call, other.call, t)!,
      onCall: Color.lerp(onCall, other.onCall, t)!,
      hangup: Color.lerp(hangup, other.hangup, t)!,
      onHangup: Color.lerp(onHangup, other.onHangup, t)!,
    );
  }
}

ThemeData appTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: brandBlue,
    brightness: brightness,
    // Mantiene el azul de la marca en vez del lavanda que da la variante por defecto.
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    extensions: const [CallColors.standard],
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
  );
}

/// Botón redondo de llamada (llamar, contestar, rechazar, colgar) con texto debajo.
class CallActionButton extends StatelessWidget {
  const CallActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.hangup = false,
    this.size = 72,
    this.showLabel = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool hangup;
  final double size;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final colors = CallColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final bg = !enabled
        ? scheme.onSurface.withValues(alpha: 0.12)
        : hangup
        ? colors.hangup
        : colors.call;
    final fg = !enabled
        ? scheme.onSurface.withValues(alpha: 0.38)
        : hangup
        ? colors.onHangup
        : colors.onCall;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: label,
          child: Material(
            color: bg,
            shape: const CircleBorder(),
            elevation: enabled ? 2 : 0,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox.square(
                dimension: size,
                child: Icon(icon, color: fg, size: size * 0.42),
              ),
            ),
          ),
        ),
        if (showLabel) ...[
          const SizedBox(height: 8),
          Text(label, style: Theme.of(context).textTheme.labelLarge),
        ],
      ],
    );
  }
}

/// Avatar con iniciales (o un icono si no hay nombre).
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.name, this.radius = 20, this.icon});

  final String? name;
  final double radius;
  final IconData? icon;

  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '';
    String first(String s) => String.fromCharCode(s.runes.first);
    return (first(parts.first) + (parts.length > 1 ? first(parts.last) : '')).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = name?.trim() ?? '';
    final hasLetters = RegExp(r'[^\d\s+*#()-]').hasMatch(n);
    return CircleAvatar(
      radius: radius,
      // Tono claro del primario (no el contenedor saturado que da la variante fidelity).
      backgroundColor: scheme.primaryFixed,
      foregroundColor: scheme.onPrimaryFixedVariant,
      child: hasLetters
          ? Text(initialsOf(n), style: TextStyle(fontSize: radius * 0.8))
          : Icon(icon ?? Icons.person, size: radius * 1.1),
    );
  }
}
