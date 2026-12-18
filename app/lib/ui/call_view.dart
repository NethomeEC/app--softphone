import 'dart:async';

import 'package:flutter/material.dart';

import '../core/softphone_controller.dart';
import '../src/rust/api/softphone.dart' show CallStatus, MediaStatus;
import 'dialer.dart';

/// Llamada entrante, saliente o en curso.
class CallView extends StatefulWidget {
  const CallView({super.key, required this.controller, required this.call});

  final SoftphoneController controller;
  final CallInfo call;

  @override
  State<CallView> createState() => _CallViewState();
}

class _CallViewState extends State<CallView> {
  Timer? _ticker;
  bool _showKeypad = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _statusText(CallInfo c) {
    if (c.ended) return 'Llamada finalizada${c.endReason != null ? ' (${c.endReason})' : ''}';
    if (c.held) return 'En espera';
    if (c.media == MediaStatus.remoteHold) return 'En espera (remoto)';
    return switch (c.status) {
      CallStatus.calling => 'Llamando…',
      CallStatus.incoming => 'Llamada entrante',
      CallStatus.early => c.incoming ? 'Llamada entrante' : 'Sonando…',
      CallStatus.connecting => 'Conectando…',
      CallStatus.confirmed => _elapsed(c.connectedAt),
      CallStatus.disconnected => 'Llamada finalizada',
    };
  }

  static String _elapsed(DateTime? since) {
    if (since == null) return 'En curso';
    final d = DateTime.now().difference(since);
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.call;
    final ctl = widget.controller;
    final text = Theme.of(context).textTheme;
    final ringing = c.incoming && (c.status == CallStatus.incoming || c.status == CallStatus.early);
    final active = c.status == CallStatus.confirmed && !c.ended;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 24),
          const CircleAvatar(radius: 40, child: Icon(Icons.person, size: 48)),
          const SizedBox(height: 16),
          Text(c.remote, style: text.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(_statusText(c), style: text.titleMedium),
          const SizedBox(height: 8),
          if (c.media != MediaStatus.none)
            Chip(
              avatar: Icon(c.secure ? Icons.lock : Icons.lock_open, size: 18),
              label: Text(c.secure ? 'Audio cifrado (SRTP)' : 'Audio sin cifrar'),
              backgroundColor: c.secure ? null : Theme.of(context).colorScheme.errorContainer,
            ),
          Expanded(
            child: _showKeypad && active
                ? Dialer(onKey: (k) => ctl.dtmf(k))
                : const SizedBox.shrink(),
          ),
          if (active)
            Wrap(
              spacing: 16,
              children: [
                _Toggle(
                  icon: c.muted ? Icons.mic_off : Icons.mic,
                  label: 'Silencio',
                  on: c.muted,
                  onTap: ctl.toggleMute,
                ),
                _Toggle(icon: Icons.pause, label: 'Espera', on: c.held, onTap: ctl.toggleHold),
                _Toggle(
                  icon: Icons.dialpad,
                  label: 'Teclado',
                  on: _showKeypad,
                  onTap: () => setState(() => _showKeypad = !_showKeypad),
                ),
              ],
            ),
          const SizedBox(height: 24),
          if (c.ended)
            FilledButton(onPressed: ctl.dismissCall, child: const Text('Cerrar'))
          else if (ringing)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _RoundButton(
                  color: Colors.red,
                  icon: Icons.call_end,
                  tag: 'reject',
                  onTap: ctl.reject,
                ),
                _RoundButton(
                  color: Colors.green,
                  icon: Icons.call,
                  tag: 'answer',
                  onTap: ctl.answer,
                ),
              ],
            )
          else
            _RoundButton(color: Colors.red, icon: Icons.call_end, tag: 'hangup', onTap: ctl.hangup),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.icon, required this.label, required this.on, required this.onTap});

  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(isSelected: on, iconSize: 28, onPressed: onTap, icon: Icon(icon)),
        Text(label),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.color,
    required this.icon,
    required this.tag,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final String tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.large(
      heroTag: tag,
      backgroundColor: color,
      foregroundColor: Colors.white,
      onPressed: onTap,
      child: Icon(icon),
    );
  }
}
