import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';

/// Logs del motor SIP (ya redactados en Rust) para diagnóstico.
class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key, required this.controller});

  final SoftphoneController controller;

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = widget.controller.logs.join('\n');
    return Scaffold(
      appBar: AppBar(
        title: Text(l.logsTitle),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy),
            label: Text(l.logsCopyAll),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.logsCopied)));
              }
            },
          ),
        ],
      ),
      // Un único bloque de texto: se puede seleccionar cualquier rango, no sólo una línea.
      body: SingleChildScrollView(
        reverse: true,
        padding: const EdgeInsets.all(8),
        child: SelectableText(
          text,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.4),
        ),
      ),
    );
  }
}
