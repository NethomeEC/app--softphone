import 'package:flutter/material.dart';

import '../core/contacts.dart';
import '../l10n/gen/app_localizations.dart';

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
        final showDeviceCard = book.device.supported && !book.deviceEnabled && query.isEmpty;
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
                  leading: const Icon(Icons.search),
                  trailing: [
                    if (query.isNotEmpty)
                      IconButton(icon: const Icon(Icons.close), onPressed: _query.clear),
                  ],
                ),
              ),
              if (showDeviceCard)
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: ListTile(
                    leading: const Icon(Icons.contacts_outlined),
                    title: Text(l.contactsDeviceTitle),
                    subtitle: Text(l.contactsDeviceBody),
                    trailing: FilledButton.tonal(
                      onPressed: () => _enableDevice(context),
                      child: Text(l.contactsDeviceAllow),
                    ),
                  ),
                ),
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
                        children: [
                          if (favorites.isNotEmpty) ...[
                            _Header(l.contactsFavorites),
                            for (final c in favorites) _tile(context, c),
                            _Header(l.contactsAll),
                          ],
                          for (final c in results) _tile(context, c),
                        ],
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

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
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
    return ListTile(
      leading: CircleAvatar(child: Text(c.initials)),
      title: Row(
        children: [
          Flexible(child: Text(c.name, overflow: TextOverflow.ellipsis)),
          if (c.favorite)
            const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.star, size: 16)),
        ],
      ),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => _call(context),
      trailing: PopupMenuButton<String>(
        onSelected: (action) async {
          switch (action) {
            case 'favorite':
              await book.setFavorite(c, !c.favorite);
            case 'edit':
              if (context.mounted) await editContact(context, book, contact: c);
            case 'delete':
              if (context.mounted) await _confirmDelete(context);
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'favorite',
            child: Text(c.favorite ? l.contactFavoriteRemove : l.contactFavoriteAdd),
          ),
          if (c.editable) ...[
            PopupMenuItem(value: 'edit', child: Text(l.edit)),
            PopupMenuItem(value: 'delete', child: Text(l.delete)),
          ],
        ],
      ),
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
