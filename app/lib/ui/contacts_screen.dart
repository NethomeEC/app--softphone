import 'package:flutter/material.dart';

import '../core/contacts.dart';
import '../l10n/gen/app_localizations.dart';
import 'person_row.dart';
import 'theme.dart';

/// Pestaña de contactos: búsqueda, favoritos y todos. Tocar llama (o pide el número si hay
/// varios).
class ContactsTab extends StatefulWidget {
  const ContactsTab({super.key, required this.book, required this.onCall});

  final ContactBook book;
  final Future<void> Function(String number) onCall;

  @override
  State<ContactsTab> createState() => _ContactsTabState();
}

class _ContactsTabState extends State<ContactsTab> {
  final _query = TextEditingController();

  ContactBook get book => widget.book;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _enableDevice(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await book.setDeviceEnabled(true)) {
      messenger.showSnackBar(SnackBar(content: Text(l.contactsDeviceDenied)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([book, _query]),
      builder: (context, _) {
        final query = _query.text;
        final results = book.search(query);
        final favorites = query.isEmpty ? book.favorites : const <Contact>[];
        final showDeviceCard =
            book.device.supported &&
            !book.deviceEnabled &&
            !book.devicePromptDismissed &&
            query.isEmpty;
        return Scaffold(
          floatingActionButton: FloatingActionButton(
            heroTag: 'addContact',
            tooltip: l.contactAdd,
            onPressed: () => editContact(context, book),
            child: const Icon(Icons.person_add_alt_1),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: SearchBar(
                  controller: _query,
                  hintText: l.contactsSearch,
                  elevation: const WidgetStatePropertyAll(0),
                  leading: const Icon(Icons.search),
                  trailing: [
                    if (query.isNotEmpty)
                      IconButton(icon: const Icon(Icons.close), onPressed: _query.clear),
                  ],
                ),
              ),
              if (showDeviceCard)
                Card.outlined(
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                    child: Row(
                      children: [
                        const Icon(Icons.contacts_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l.contactsDeviceTitle,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _enableDevice(context),
                          child: Text(l.contactsDeviceAllow),
                        ),
                        IconButton(
                          tooltip: l.close,
                          icon: const Icon(Icons.close),
                          onPressed: book.dismissDevicePrompt,
                        ),
                      ],
                    ),
                  ),
                ),
              if (favorites.isNotEmpty)
                _FavoritesRow(favorites: favorites, onCall: (n) => widget.onCall(n)),
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            query.isEmpty ? l.contactsEmpty : l.contactsNoResults,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 88),
                        children: [for (final c in results) _tile(context, c)],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tile(BuildContext context, Contact c) =>
      ContactTile(contact: c, book: book, onCall: (n) => widget.onCall(n));
}

/// Favoritos en una fila horizontal: tocar uno llama.
class _FavoritesRow extends StatelessWidget {
  const _FavoritesRow({required this.favorites, required this.onCall});

  final List<Contact> favorites;
  final void Function(String number) onCall;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      label: l.contactsFavorites,
      child: SizedBox(
        height: 96,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          itemCount: favorites.length,
          separatorBuilder: (_, _) => const SizedBox(width: 4),
          itemBuilder: (context, i) {
            final c = favorites[i];
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final n = await pickNumber(context, c);
                if (n != null) onCall(n);
              },
              child: SizedBox(
                width: 76,
                child: Column(
                  children: [
                    InitialsAvatar(name: c.name, radius: 26),
                    const SizedBox(height: 6),
                    Text(
                      c.name.split(' ').first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Un contacto con su menú (favorito, editar, borrar).
class ContactTile extends StatelessWidget {
  const ContactTile({super.key, required this.contact, required this.book, required this.onCall});

  final Contact contact;
  final ContactBook book;
  final void Function(String number) onCall;

  Future<void> _call(BuildContext context) async {
    final number = await pickNumber(context, contact);
    if (number != null) onCall(number);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = contact;
    final subtitle = [c.numbers.join(', '), if (!c.editable) l.contactFromDevice].join(' · ');
    return PersonRow(
      avatarName: c.name,
      title: c.name,
      titleTrailing: c.favorite
          ? Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(Icons.star, size: 16, semanticLabel: l.contactsFavorites),
            )
          : null,
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      menu: [
        PopupMenuItem(value: () => _call(context), child: Text(l.dialCall)),
        PopupMenuItem(
          value: () => book.setFavorite(c, !c.favorite),
          child: Text(c.favorite ? l.contactFavoriteRemove : l.contactFavoriteAdd),
        ),
        if (c.editable) ...[
          PopupMenuItem(
            value: () => editContact(context, book, contact: c),
            child: Text(l.edit),
          ),
          PopupMenuItem(value: () => _confirmDelete(context), child: Text(l.delete)),
        ],
      ],
      onTap: () => _call(context),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.contactDeleteTitle),
        content: Text(l.contactDeleteBody(contact.name)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok ?? false) await book.delete(contact);
  }
}

/// El número a llamar: el único que tenga o el que elija el usuario.
Future<String?> pickNumber(BuildContext context, Contact contact) async {
  if (contact.numbers.length == 1) return contact.numbers.first;
  final l = AppLocalizations.of(context);
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              l.contactPickNumber(contact.name),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final n in contact.numbers)
            ListTile(
              leading: const Icon(Icons.call),
              title: Text(n),
              onTap: () => Navigator.of(context).pop(n),
            ),
        ],
      ),
    ),
  );
}

/// Abre el editor para crear ([contact] null, opcionalmente con [number]) o editar.
Future<void> editContact(
  BuildContext context,
  ContactBook book, {
  Contact? contact,
  String? number,
}) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => ContactEditor(book: book, contact: contact, number: number),
  ),
);

class ContactEditor extends StatefulWidget {
  const ContactEditor({super.key, required this.book, this.contact, this.number});

  final ContactBook book;
  final Contact? contact;
  final String? number;

  @override
  State<ContactEditor> createState() => _ContactEditorState();
}

class _ContactEditorState extends State<ContactEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.contact?.name ?? '');
  late final List<TextEditingController> _numbers = [
    for (final n in widget.contact?.numbers ?? [widget.number ?? ''])
      TextEditingController(text: n),
  ];
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    for (final c in _numbers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final numbers = [for (final c in _numbers) c.text.trim()]..removeWhere((n) => n.isEmpty);
    setState(() => _saving = true);
    final existing = widget.contact;
    if (existing == null) {
      await widget.book.add(_name.text, numbers);
    } else {
      await widget.book.update(existing.copyWith(name: _name.text, numbers: numbers));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.contact == null ? l.contactAdd : l.contactEdit),
        actions: [TextButton(onPressed: _saving ? null : _save, child: Text(l.save))],
      ),
      body: Form(
        key: _form,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextFormField(
                  controller: _name,
                  autofocus: widget.contact == null,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: l.contactName,
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty ? l.contactNameRequired : null,
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _numbers.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TextFormField(
                      controller: _numbers[i],
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: l.contactNumber,
                        prefixIcon: const Icon(Icons.call_outlined),
                        suffixIcon: _numbers.length > 1
                            ? IconButton(
                                tooltip: l.delete,
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () => setState(() => _numbers.removeAt(i).dispose()),
                              )
                            : null,
                      ),
                      validator: (_) => i == 0 && _numbers.every((c) => c.text.trim().isEmpty)
                          ? l.contactNumberRequired
                          : null,
                    ),
                  ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(l.contactAddNumber),
                    onPressed: () => setState(() => _numbers.add(TextEditingController())),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
