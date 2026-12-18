import 'package:flutter/material.dart';

import '../core/call_history.dart';
import '../core/softphone_controller.dart';

/// Historial local de llamadas. Tocar una entrada vuelve a llamar.
class Recents extends StatelessWidget {
  const Recents({super.key, required this.controller, required this.onCall});

  final SoftphoneController controller;
  final Future<void> Function(String number) onCall;

  @override
  Widget build(BuildContext context) {
    final history = controller.history;
    if (history.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.history, size: 48),
              SizedBox(height: 12),
              Text('Aún no hay llamadas', textAlign: TextAlign.center),
              SizedBox(height: 4),
              Text('El historial se guarda sólo en este dispositivo.', textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    final now = DateTime.now();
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
            child: const Icon(Icons.delete_outline),
          ),
          onDismissed: (_) => controller.deleteHistoryEntry(r),
          child: _RecordTile(record: r, now: now, onCall: () => onCall(r.number)),
        );
      },
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record, required this.now, required this.onCall});

  final CallRecord record;
  final DateTime now;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final missed = record.result == CallResult.missed;
    final (icon, label) = switch ((record.direction, record.result)) {
      (_, CallResult.missed) => (Icons.call_missed, 'Perdida'),
      (_, CallResult.rejected) => (Icons.call_end, 'Rechazada'),
      (CallDirection.incoming, _) => (Icons.call_received, 'Entrante'),
      (CallDirection.outgoing, CallResult.answered) => (Icons.call_made, 'Saliente'),
      (CallDirection.outgoing, CallResult.cancelled) => (Icons.call_made, 'Cancelada'),
      (CallDirection.outgoing, _) => (Icons.call_missed_outgoing, 'No contestada'),
    };
    final details = [
      label,
      if (record.duration > Duration.zero) formatDuration(record.duration),
      if (record.name != null && record.name!.isNotEmpty) record.number,
    ].join(' · ');
    return ListTile(
      leading: Icon(icon, color: missed ? scheme.error : null, semanticLabel: label),
      title: Text(
        record.displayName,
        style: missed ? TextStyle(color: scheme.error) : null,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(details),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (record.secure)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.lock_outline, size: 16, semanticLabel: 'Cifrada'),
            ),
          Text(formatWhen(record.startedAt, now)),
        ],
      ),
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

/// Hoy: `14:05`; ayer: `Ayer`; esta semana: día; si no, `dd/mm/aaaa`.
String formatWhen(DateTime t, DateTime now) {
  String two(int v) => v.toString().padLeft(2, '0');
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return '${two(t.hour)}:${two(t.minute)}';
  if (diff == 1) return 'Ayer';
  if (diff < 7) return const ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'][t.weekday - 1];
  return '${two(t.day)}/${two(t.month)}/${t.year}';
}
