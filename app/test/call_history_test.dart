import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:librevoice/core/call_history.dart';
import 'package:librevoice/core/softphone_controller.dart';
import 'package:librevoice/ui/recents.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  test('clasifica cómo terminó cada llamada', () {
    CallResult c({
      bool incoming = false,
      bool connected = false,
      bool local = false,
      int code = 0,
    }) => CallRecord.classify(
      incoming: incoming,
      connected: connected,
      endedLocally: local,
      code: code,
    );

    expect(c(connected: true), CallResult.answered);
    expect(c(incoming: true, connected: true), CallResult.answered);
    expect(c(incoming: true), CallResult.missed);
    expect(c(incoming: true, local: true), CallResult.rejected);
    expect(c(local: true), CallResult.cancelled);
    expect(c(code: 487), CallResult.cancelled);
    expect(c(code: 486), CallResult.failed);
  });

  test('guarda y lee el historial', () async {
    final dir = await Directory.systemTemp.createTemp('history');
    addTearDown(() => dir.delete(recursive: true));
    final store = CallHistoryStore(directory: dir);
    expect(await store.load(), isEmpty);

    final record = CallRecord(
      number: '1002',
      name: 'Ana',
      direction: CallDirection.incoming,
      result: CallResult.answered,
      startedAt: DateTime(2026, 12, 18, 10, 30),
      duration: const Duration(seconds: 75),
      secure: true,
    );
    await store.save([record]);
    final loaded = await store.load();
    expect(loaded, hasLength(1));
    expect(loaded.single.number, '1002');
    expect(loaded.single.name, 'Ana');
    expect(loaded.single.result, CallResult.answered);
    expect(loaded.single.duration, const Duration(seconds: 75));
    expect(loaded.single.secure, isTrue);
    expect(loaded.single.startedAt, DateTime(2026, 12, 18, 10, 30));
  });

  test('un fichero corrupto no rompe la app', () async {
    final dir = await Directory.systemTemp.createTemp('history');
    addTearDown(() => dir.delete(recursive: true));
    await File('${dir.path}/call_history.json').writeAsString('{no es json');
    expect(await CallHistoryStore(directory: dir).load(), isEmpty);
  });

  test('extrae número y nombre del URI remoto', () {
    expect(SoftphoneController.parseRemote('"Ana" <sip:1002@pbx>'), ('1002', 'Ana'));
    expect(SoftphoneController.parseRemote('<sip:1002@pbx;transport=tls>'), ('1002', null));
    expect(SoftphoneController.parseRemote('sip:+593991234567@pbx;user=phone'), (
      '+593991234567',
      null,
    ));
    expect(SoftphoneController.parseRemote('desconocido'), ('desconocido', null));
  });

  test('formatea duraciones y fechas', () {
    expect(formatDuration(const Duration(seconds: 75)), '01:15');
    expect(formatDuration(const Duration(hours: 1, seconds: 5)), '1:00:05');
    final now = DateTime(2026, 12, 18, 12);
    expect(formatWhen(DateTime(2026, 12, 18, 9, 5), now, 'es', 'Ayer'), '9:05');
    expect(formatWhen(DateTime(2026, 12, 17, 9, 5), now, 'es', 'Ayer'), 'Ayer');
    expect(formatWhen(DateTime(2026, 12, 1), now, 'es', 'Ayer'), '1/12/2026');
    expect(formatWhen(DateTime(2026, 12, 1), now, 'en', 'Yesterday'), '12/1/2026');
  });
}
