import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../core/certificates.dart';
import '../core/softphone_controller.dart';
import '../l10n/gen/app_localizations.dart';

/// CAs propias de confianza (para PBX con certificado autofirmado o de una CA privada).
class CertificatesScreen extends StatelessWidget {
  const CertificatesScreen({super.key, required this.controller});

  final SoftphoneController controller;

  Future<void> _import(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final file = await FilePicker.pickFile();
    if (file == null) return;
    final bytes = await file.readAsBytes();
    String message;
    try {
      final added = await controller.importCertificates(bytes);
      message = added == 0 ? l.certAlreadyTrusted : l.certAdded(added);
    } on FormatException {
      message = l.certInvalid;
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _remove(BuildContext context, TrustedCertificate cert) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.certRemoveTitle),
        content: Text('${cert.subject}\n\n${l.certRemoveBody}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l.certRemove)),
        ],
      ),
    );
    if (ok ?? false) await controller.removeCertificate(cert);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final dateFormat = DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag());
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final certs = controller.trustedCertificates;
        return Scaffold(
          appBar: AppBar(title: Text(l.certTitle)),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _import(context),
            icon: const Icon(Icons.file_open_outlined),
            label: Text(l.certImport),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  Padding(padding: const EdgeInsets.all(16), child: Text(l.certExplain)),
                  if (certs.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(l.certEmpty, style: Theme.of(context).textTheme.bodyLarge),
                    ),
                  for (final c in certs)
                    Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        leading: Icon(
                          c.expired ? Icons.gpp_bad_outlined : Icons.verified_user_outlined,
                          color: c.expired ? Theme.of(context).colorScheme.error : null,
                        ),
                        title: Text(c.subject),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (c.notAfter != null)
                              Text(
                                c.expired
                                    ? l.certExpired(dateFormat.format(c.notAfter!.toLocal()))
                                    : l.certExpires(dateFormat.format(c.notAfter!.toLocal())),
                              ),
                            const SizedBox(height: 4),
                            Text(l.certFingerprint),
                            SelectableText(
                              c.sha256,
                              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                            ),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: IconButton(
                          tooltip: l.certRemove,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _remove(context, c),
                        ),
                        onLongPress: () => Clipboard.setData(ClipboardData(text: c.sha256)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
