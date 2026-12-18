// Almacenes aislados para los tests de integración: nunca leen ni escriben la cuenta,
// el llavero, las CAs ni el historial reales del usuario (comparten contenedor con la app).
import 'dart:io';

import 'package:librevoice/core/account_store.dart';
import 'package:librevoice/core/call_history.dart';
import 'package:librevoice/core/certificates.dart';
import 'package:librevoice/core/contacts.dart';
import 'package:librevoice/core/softphone_controller.dart';

class MemoryAccountStore extends AccountStore {
  List<AccountSettings> saved = [];
  String? selected;

  @override
  Future<List<AccountSettings>> loadAll() async => saved;

  @override
  Future<String?> loadSelected() async => selected;

  @override
  Future<void> saveSelected(String? id) async => selected = id;

  @override
  Future<void> saveAll(List<AccountSettings> accounts, {AccountSettings? changed}) async =>
      saved = [...accounts];

  @override
  Future<void> deleteSecret(String id) async {}
}

/// Controlador con almacenes temporales.
Future<SoftphoneController> isolatedController() async {
  final dir = await Directory.systemTemp.createTemp('librevoice-test');
  return SoftphoneController(
    store: MemoryAccountStore(),
    history: CallHistoryStore(directory: dir),
    certificates: CertificateStore(directory: dir),
    contacts: ContactBook(store: ContactStore(directory: dir)),
  );
}
