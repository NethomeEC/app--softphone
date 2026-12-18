import 'dart:async';

import 'package:flutter/material.dart';

import '../core/call_integration.dart';
import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../src/rust/api/softphone.dart' show CallStatus, MediaStatus;
import 'dialer.dart';
import 'recents.dart' show formatDuration;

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

  String _statusText(AppLocalizations l, CallInfo c) {
    if (c.ended && c.transferredTo != null) return l.callTransferred(c.transferredTo!);
    if (c.transferringTo != null && !c.ended) return l.callTransferring(c.transferringTo!);
    if (c.ended) {
      final reason = c.endCode >= 300 ? '${c.endCode} ${c.endReason}'.trim() : '';
      return reason.isEmpty ? l.callEnded : l.callEndedReason(reason);
    }
    if (c.held) return l.callOnHold;
    if (c.media == MediaStatus.remoteHold) return l.callRemoteHold;
    return switch (c.status) {
      CallStatus.calling => l.callCalling,
      CallStatus.incoming => l.callIncoming,
      CallStatus.early => c.incoming ? l.callIncoming : l.callRinging,
      CallStatus.connecting => l.callConnecting,
      CallStatus.confirmed =>
        c.connectedAt == null
            ? l.callInProgress
            : formatDuration(DateTime.now().difference(c.connectedAt!)),
      CallStatus.disconnected => l.callEnded,
    };
  }

  static String routeLabel(AppLocalizations l, AudioRoute r, String? bluetoothName) => switch (r) {
    AudioRoute.earpiece => l.routeEarpiece,
    AudioRoute.speaker => l.routeSpeaker,
    AudioRoute.bluetooth => bluetoothName ?? l.routeBluetooth,
    AudioRoute.headset => l.routeHeadset,
  };

  static IconData routeIcon(AudioRoute r) => switch (r) {
    AudioRoute.earpiece => Icons.phone_in_talk,
    AudioRoute.speaker => Icons.volume_up,
    AudioRoute.bluetooth => Icons.bluetooth_audio,
    AudioRoute.headset => Icons.headset,
  };

  Future<void> _pickRoute(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final routes = widget.controller.audioRoutes;
    final picked = await showModalBottomSheet<AudioRoute>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(l.audioRouteTitle, style: Theme.of(context).textTheme.titleMedium),
            ),
            for (final r in AudioRoute.values)
              if (routes.available.contains(r))
                ListTile(
                  leading: Icon(routeIcon(r)),
                  title: Text(routeLabel(l, r, routes.bluetoothName)),
                  trailing: routes.current == r ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(context).pop(r),
                ),
          ],
        ),
      ),
    );
    if (picked != null) await widget.controller.setAudioRoute(picked);
  }

  Future<void> _transfer(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final dest = await showDialog<String>(
      context: context,
      builder: (context) => const _TransferDialog(),
    );
    if (dest == null || dest.trim().isEmpty) return;
    final error = await widget.controller.transfer(dest);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(l.transferFailed(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = widget.call;
    final ctl = widget.controller;
    final text = Theme.of(context).textTheme;
    final active = c.status == CallStatus.confirmed && !c.ended;
    final routes = ctl.audioRoutes;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 24),
          const CircleAvatar(radius: 40, child: Icon(Icons.person, size: 48)),
          const SizedBox(height: 16),
          Text(c.remote, style: text.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(_statusText(l, c), style: text.titleMedium, textAlign: TextAlign.center),
          if (c.transferError != null && !c.ended)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l.transferFailed(c.transferError!),
                style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error),
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 8),
          if (c.media != MediaStatus.none)
            Chip(
              avatar: Icon(c.secure ? Icons.lock : Icons.lock_open, size: 18),
              label: Text(c.secure ? l.audioEncrypted : l.audioNotEncrypted),
              backgroundColor: c.secure ? null : Theme.of(context).colorScheme.errorContainer,
            ),
          Expanded(
            child: _showKeypad && active
                ? Dialer(onKey: (k) => ctl.dtmf(k))
                : const SizedBox.shrink(),
          ),
          if (!c.ended && !c.ringing)
            Wrap(
              spacing: 16,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                _Toggle(
                  icon: c.muted ? Icons.mic_off : Icons.mic,
                  label: l.actionMute,
                  on: c.muted,
                  onTap: active ? ctl.toggleMute : null,
                ),
                if (routes.available.length >= 2)
                  routes.needsPicker
                      ? _Toggle(
                          icon: routeIcon(routes.current ?? AudioRoute.earpiece),
                          label: routes.current == null
                              ? l.actionAudio
                              : routeLabel(l, routes.current!, routes.bluetoothName),
                          on: routes.current != null && routes.current != AudioRoute.earpiece,
                          onTap: () => _pickRoute(context),
                        )
                      : _Toggle(
                          icon: Icons.volume_up,
                          label: l.actionSpeaker,
                          on: routes.current == AudioRoute.speaker,
                          onTap: ctl.toggleSpeaker,
                        ),
                _Toggle(
                  icon: Icons.pause,
                  label: l.actionHold,
                  on: c.held,
                  onTap: active ? ctl.toggleHold : null,
                ),
                _Toggle(
                  icon: Icons.dialpad,
                  label: l.actionKeypad,
                  on: _showKeypad,
                  onTap: active ? () => setState(() => _showKeypad = !_showKeypad) : null,
                ),
                _Toggle(
                  icon: Icons.phone_forwarded,
                  label: l.actionTransfer,
                  on: c.transferringTo != null,
                  onTap: active && c.transferringTo == null ? () => _transfer(context) : null,
                ),
              ],
            ),
          const SizedBox(height: 24),
          if (c.ended)
            FilledButton(onPressed: ctl.dismissCall, child: Text(l.close))
          else if (c.ringing)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _RoundButton(
                  color: Colors.red,
                  icon: Icons.call_end,
                  tag: 'reject',
                  tooltip: l.actionReject,
                  onTap: ctl.reject,
                ),
                _RoundButton(
                  color: Colors.green,
                  icon: Icons.call,
                  tag: 'answer',
                  tooltip: l.actionAnswer,
                  onTap: ctl.answer,
                ),
              ],
            )
          else
            _RoundButton(
              color: Colors.red,
              icon: Icons.call_end,
              tag: 'hangup',
              tooltip: l.actionHangup,
              onTap: ctl.hangup,
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// Pide el destino de la transferencia ciega.
class _TransferDialog extends StatefulWidget {
  const _TransferDialog();

  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<_TransferDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_text.text.trim());

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.transferTitle),
      content: TextField(
        controller: _text,
        autofocus: true,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(hintText: l.transferHint),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.cancel)),
        ListenableBuilder(
          listenable: _text,
          builder: (context, _) => FilledButton(
            onPressed: _text.text.trim().isEmpty ? null : _submit,
            child: Text(l.actionTransfer),
          ),
        ),
      ],
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.icon, required this.label, required this.on, required this.onTap});

  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filledTonal(
            isSelected: on,
            iconSize: 28,
            tooltip: label,
            onPressed: onTap,
            icon: Icon(icon),
          ),
          Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.color,
    required this.icon,
    required this.tag,
    required this.tooltip,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final String tag;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.large(
      heroTag: tag,
      tooltip: tooltip,
      backgroundColor: color,
      foregroundColor: Colors.white,
      onPressed: onTap,
      child: Icon(icon),
    );
  }
}
