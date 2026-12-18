import 'package:flutter/material.dart';

import 'theme.dart';

/// Fila común de Recientes y Contactos: avatar, nombre, detalle, dato a la derecha (hora) y
/// menú. Todas las filas tienen menú para que la columna derecha quede alineada.
class PersonRow extends StatelessWidget {
  const PersonRow({
    super.key,
    required this.avatarName,
    required this.title,
    required this.subtitle,
    this.titleColor,
    this.titleTrailing,
    this.trailing,
    required this.menu,
    required this.onTap,
  });

  /// Nombre para las iniciales del avatar (null o sólo números: icono de persona).
  final String? avatarName;
  final String title;
  final Widget subtitle;
  final Color? titleColor;

  /// Junto al título (p. ej. la estrella de favorito).
  final Widget? titleTrailing;

  /// A la derecha, antes del menú (p. ej. la hora).
  final Widget? trailing;
  final List<PopupMenuEntry<VoidCallback>> menu;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: InitialsAvatar(name: avatarName),
      title: Row(
        children: [
          Flexible(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: titleColor == null ? null : TextStyle(color: titleColor),
            ),
          ),
          ?titleTrailing,
        ],
      ),
      subtitle: subtitle,
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?trailing,
          PopupMenuButton<VoidCallback>(onSelected: (action) => action(), itemBuilder: (_) => menu),
        ],
      ),
    );
  }
}
