import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/softphone_controller.dart';

/// Logs de pjsip (ya redactados en Rust) para diagnóstico.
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
    final logs = widget.controller.logs;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Logs SIP'),
        actions: [
          IconButton(
            tooltip: 'Copiar',
            icon: const Icon(Icons.copy),
            onPressed: () => Clipboard.setData(ClipboardData(text: logs.join('\n'))),
          ),
        ],
      ),
      body: ListView.builder(
        reverse: true,
        padding: const EdgeInsets.all(8),
        itemCount: logs.length,
        itemBuilder: (_, i) => SelectableText(
          logs[logs.length - 1 - i],
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      ),
    );
  }
}
