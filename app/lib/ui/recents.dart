import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/call_history.dart';
import '../core/contacts.dart';
import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';
import 'contacts_screen.dart' show editContact;
import 'person_row.dart';

/// Historial local de llamadas. Tocar una entrada vuelve a llamar.
class Recents extends StatelessWidget {
  const Recents({super.key, required this.controller, required this.onCall});

  final SoftphoneController controller;

  /// Devuelve la llamada por la cuenta por la que fue (null si no se sabe).
  final Future<void> Function(String number, String? accountId) onCall;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final history = controller.history;
    if (history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.history, size: 48),
              const SizedBox(height: 12),
              Text(l.recentsEmpty, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(l.recentsLocalOnly, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    final now = DateTime.now();
    final locale = Localizations.localeOf(context).toLanguageTag();
    final book = controller.contacts;
    return ListView.builder(
      itemCount: history.length,
      itemBuilder: (context, i) {
        final r = history[i];
        return Dismissible(
          key: ObjectKey(r),
          direction: DismissDirection.endToStart,
          background: Container(
            color: Theme.of(context).colorScheme.errorContainer,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: Icon(Icons.delete_outline, semanticLabel: l.delete),
          ),
          onDismissed: (_) => controller.deleteHistoryEntry(r),
          child: _RecordTile(
            record: r,
            contact: book.lookup(r.number),
            onAddContact: () => editContact(context, book, number: r.number),
            onDelete: () => controller.deleteHistoryEntry(r),
            when: formatWhen(r.startedAt, now, locale, l.yesterday),
            onCall: () => onCall(r.number, r.accountId),
          ),
        );
      },
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.record,
    required this.contact,
    required this.onAddContact,
    required this.onDelete,
    required this.when,
    required this.onCall,
  });

  final CallRecord record;

  /// Contacto con este número, si lo hay (su nombre manda sobre el que envió la red).
  final Contact? contact;
  final VoidCallback onAddContact;
  final VoidCallback onDelete;
  final String when;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final missed = record.result == CallResult.missed;
    final (icon, label) = switch ((record.direction, record.result)) {
      (_, CallResult.missed) => (Icons.call_missed, l.historyMissed),
      (_, CallResult.rejected) => (Icons.call_end, l.historyRejected),
      (CallDirection.incoming, _) => (Icons.call_received, l.historyIncoming),
      (CallDirection.outgoing, CallResult.answered) => (Icons.call_made, l.historyOutgoing),
      (CallDirection.outgoing, CallResult.cancelled) => (Icons.call_made, l.historyCancelled),
      (CallDirection.outgoing, _) => (Icons.call_missed_outgoing, l.historyNotAnswered),
    };
    final name = contact?.name ?? record.name;
    final hasName = name != null && name.isNotEmpty;
    final details = [
      label,
      if (record.duration > Duration.zero) formatDuration(record.duration),
      if (hasName) record.number,
    ].join(' · ');
    final detailColor = missed ? scheme.error : scheme.onSurfaceVariant;
    return PersonRow(
      avatarName: hasName ? name : null,
      title: hasName ? name : record.number,
      titleColor: missed ? scheme.error : null,
      subtitle: Row(
        children: [
          Icon(icon, size: 16, color: detailColor, semanticLabel: label),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              details,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(color: detailColor),
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (record.secure)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(
                Icons.lock_outline,
                size: 14,
                color: scheme.onSurfaceVariant,
                semanticLabel: l.historyEncrypted,
              ),
            ),
          Text(when, style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
        ],
      ),
      menu: [
        PopupMenuItem(value: onCall, child: Text(l.dialCall)),
        if (contact == null)
          PopupMenuItem(value: onAddContact, child: Text(l.contactAddToContacts)),
        PopupMenuItem(value: onDelete, child: Text(l.delete)),
      ],
      onTap: onCall,
    );
  }
}

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Hoy: hora; ayer: [yesterday]; esta semana: día abreviado; si no, fecha corta del idioma.
String formatWhen(DateTime t, DateTime now, String locale, String yesterday) {
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return DateFormat.Hm(locale).format(t);
  if (diff == 1) return yesterday;
  if (diff < 7) return DateFormat.E(locale).format(t);
  return DateFormat.yMd(locale).format(t);
}
