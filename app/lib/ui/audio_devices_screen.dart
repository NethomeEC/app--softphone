import 'package:flutter/material.dart';

import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../src/rust/api/softphone.dart' as sip;

/// Escritorio: elegir micrófono y salida de audio.
class AudioDevicesScreen extends StatefulWidget {
  const AudioDevicesScreen({super.key, required this.controller});

  final SoftphoneController controller;

  @override
  State<AudioDevicesScreen> createState() => _AudioDevicesScreenState();
}

class _AudioDevicesScreenState extends State<AudioDevicesScreen> {
  List<sip.AudioDeviceInfo> _devices = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final devices = await sip.audioDevices();
      if (mounted) setState(() => _devices = devices);
    } catch (_) {
      // motor no iniciado: lista vacía
    }
  }

  Future<void> _apply() async {
    final c = widget.controller;
    await c.setAudioDevices(c.captureDevice, c.playbackDevice);
    setState(() {});
  }

  Widget _section(String title, bool input) {
    final l = AppLocalizations.of(context);
    final c = widget.controller;
    final selected = input ? c.captureDevice : c.playbackDevice;
    final options = [
      for (final d in _devices)
        if (input ? d.inputs > 0 : d.outputs > 0) d,
    ];
    return RadioGroup<String?>(
      groupValue: selected,
      onChanged: (v) {
        if (input) {
          c.captureDevice = v;
        } else {
          c.playbackDevice = v;
        }
        _apply();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          RadioListTile<String?>(value: null, title: Text(l.audioSystemDefault)),
          for (final d in options) RadioListTile<String?>(value: d.name, title: Text(d.name)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsAudioDevices)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(children: [_section(l.audioInput, true), _section(l.audioOutput, false)]),
        ),
      ),
    );
  }
}
