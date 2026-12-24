import 'dart:async';

import 'package:flutter/material.dart';

import '../core/call_integration.dart';
import '../core/contacts.dart';
import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../src/rust/api/softphone.dart' show CallStatus, MediaStatus;
import 'dialer.dart';
import 'recents.dart' show formatDuration;
import 'theme.dart';

/// Llamada entrante, saliente o en curso, a pantalla completa.
class CallView extends StatefulWidget {
  const CallView({super.key, required this.controller, required this.call});

  final SoftphoneController controller;
  final CallInfo call;

  /// Tiempo que se ve "Llamada finalizada" antes de volver solo.
  static const closeDelay = Duration(milliseconds: 2500);

  @override
  State<CallView> createState() => _CallViewState();
}

class _CallViewState extends State<CallView> {
  Timer? _ticker;
  Timer? _closer;
  bool _showKeypad = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _closer?.cancel();
    super.dispose();
  }

  /// Al terminar, vuelve sola a la pantalla principal (con un error, algo más tarde).
  void _scheduleClose(CallInfo c) {
    if (_closer != null) return;
    final delay = c.endCode >= 300 ? CallView.closeDelay * 2 : CallView.closeDelay;
    _closer = Timer(delay, widget.controller.dismissCall);
  }

  String _statusText(AppLocalizations l, CallInfo c) {
    if (c.ended && c.transferredTo != null) return l.callTransferred(c.transferredTo!);
    if (c.transferringTo != null && !c.ended) return l.callTransferring(c.transferringTo!);
    if (c.ended) {
      // 481: la central ya no tenía la llamada; su texto ("Call/Transaction Does Not Exist") no dice nada al usuario.
      if (c.endCode == 481) return c.connectedAt == null ? l.callNotCompleted : l.callEnded;
      return c.endText.isEmpty ? l.callEnded : l.callEndedReason(c.endText);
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
      builder: (context) => _TransferDialog(book: widget.controller.contacts),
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
    final scheme = Theme.of(context).colorScheme;
    final active = c.status == CallStatus.confirmed && !c.ended;
    final hasName = c.name != null && c.name!.isNotEmpty && c.name != c.number;
    if (c.ended) _scheduleClose(c);
    if (!active && _showKeypad) _showKeypad = false;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 620;
        final header = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InitialsAvatar(name: hasName ? c.name : null, radius: compact ? 32 : 48),
            SizedBox(height: compact ? 8 : 16),
            Text(
              hasName ? c.name! : c.number,
              style: compact ? text.headlineSmall : text.headlineMedium,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (hasName)
              Text(
                c.number,
                style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            // Con varias cuentas, por cuál entra o sale la llamada.
            if (ctl.accounts.length > 1 && ctl.accountById(c.accountId) != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l.callVia(ctl.accountById(c.accountId)!.label),
                  style: text.labelLarge?.copyWith(color: scheme.primary),
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 8),
            Text(
              _statusText(l, c),
              style: text.titleMedium?.copyWith(
                color: c.ended && c.endCode >= 300 ? scheme.error : scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (c.transferError != null && !c.ended)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l.transferFailed(c.transferError!),
                  style: text.bodyMedium?.copyWith(color: scheme.error),
                  textAlign: TextAlign.center,
                ),
              ),
            if (c.media != MediaStatus.none && !c.ended) ...[
              const SizedBox(height: 12),
              _SecurityBadge(secure: c.secure),
            ],
          ],
        );

        final Widget body;
        if (_showKeypad) {
          body = Dialer(onKey: (k) => ctl.dtmf(k));
        } else if (!c.ended && !c.ringing) {
          body = Center(child: _controls(context, l, c, active));
        } else {
          body = const SizedBox.shrink();
        }

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, compact ? 8 : 32, 24, compact ? 12 : 24),
            child: Column(
              children: [
                // Con el teclado DTMF abierto la cabecera se reduce para dejarle sitio.
                if (_showKeypad)
                  Text(
                    hasName ? c.name! : c.number,
                    style: text.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                else
                  header,
                Expanded(child: body),
                _actions(context, l, c),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _controls(BuildContext context, AppLocalizations l, CallInfo c, bool active) {
    final ctl = widget.controller;
    final routes = ctl.audioRoutes;
    return Wrap(
      spacing: 12,
      runSpacing: 16,
      alignment: WrapAlignment.center,
      children: [
        _Toggle(
          icon: c.muted ? Icons.mic_off : Icons.mic_none,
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
                  icon: Icons.volume_up_outlined,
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
          on: false,
          onTap: active ? () => setState(() => _showKeypad = true) : null,
        ),
        _Toggle(
          icon: Icons.phone_forwarded_outlined,
          label: l.actionTransfer,
          on: c.transferringTo != null,
          onTap: active && c.transferringTo == null ? () => _transfer(context) : null,
        ),
      ],
    );
  }

  Widget _actions(BuildContext context, AppLocalizations l, CallInfo c) {
    final ctl = widget.controller;
    if (c.ended) {
      return TextButton(onPressed: ctl.dismissCall, child: Text(l.close));
    }
    if (c.ringing) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          CallActionButton(
            icon: Icons.call_end,
            label: l.actionReject,
            hangup: true,
            onPressed: ctl.reject,
          ),
          CallActionButton(icon: Icons.call, label: l.actionAnswer, onPressed: ctl.answer),
        ],
      );
    }
    final hangup = CallActionButton(
      icon: Icons.call_end,
      label: l.actionHangup,
      hangup: true,
      showLabel: false,
      onPressed: ctl.hangup,
    );
    if (!_showKeypad) return hangup;
    // Con el teclado DTMF: colgar en el centro y, a la derecha, volver a los controles.
    return Row(
      children: [
        const Expanded(child: SizedBox.shrink()),
        hangup,
        Expanded(
          child: Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              icon: const Icon(Icons.keyboard_arrow_down),
              label: Text(l.actionHideKeypad),
              onPressed: () => setState(() => _showKeypad = false),
            ),
          ),
        ),
      ],
    );
  }
}

/// Indica si el audio va cifrado (SRTP).
class _SecurityBadge extends StatelessWidget {
  const _SecurityBadge({required this.secure});

  final bool secure;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final fg = secure ? scheme.onSecondaryContainer : scheme.onErrorContainer;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: secure ? scheme.secondaryContainer : scheme.errorContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(secure ? Icons.lock : Icons.no_encryption_outlined, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(
              secure ? l.audioEncrypted : l.audioNotEncrypted,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

/// Control de la llamada: círculo con icono y texto debajo. Activado = color primario.
class _Toggle extends StatelessWidget {
  const _Toggle({required this.icon, required this.label, required this.on, required this.onTap});

  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final bg = on ? scheme.primary : scheme.surfaceContainerHighest;
    final fg = on ? scheme.onPrimary : scheme.onSurface;
    return SizedBox(
      width: 76,
      child: Opacity(
        opacity: enabled ? 1 : 0.38,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              toggled: on,
              label: label,
              child: Material(
                color: bg,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onTap,
                  child: SizedBox.square(dimension: 64, child: Icon(icon, color: fg, size: 28)),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Pide el destino de la transferencia ciega, con sugerencias de la agenda.
class _TransferDialog extends StatefulWidget {
  const _TransferDialog({required this.book});

  final ContactBook book;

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

  void _submit([String? number]) => Navigator.of(context).pop((number ?? _text.text).trim());

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.transferTitle),
      content: SizedBox(
        width: 360,
        child: ListenableBuilder(
          listenable: _text,
          builder: (context, _) {
            final q = _text.text.trim();
            final matches = q.isEmpty ? const <Contact>[] : widget.book.search(q, limit: 4);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _text,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: l.transferHint,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                for (final c in matches)
                  for (final n in c.numbers)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: InitialsAvatar(name: c.name, radius: 16),
                      title: Text(c.name, overflow: TextOverflow.ellipsis),
                      subtitle: Text(n),
                      onTap: () => _submit(n),
                    ),
              ],
            );
          },
        ),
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
