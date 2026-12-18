import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:librevoice/core/contacts.dart';
import 'package:librevoice/l10n/gen/app_localizations.dart';
import 'package:librevoice/ui/dialer.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('numberKey / sameNumber', () {
    test('limpia separadores y URIs', () {
      expect(numberKey('+593 (99) 123-4567'), '593991234567');
      expect(numberKey('sip:207@pbx.ejemplo.com'), '207');
      expect(numberKey('sips:Ana@pbx'), 'ana');
      expect(numberKey('*97'), '*97');
      expect(numberKey('  '), '');
    });

    test('mismo número con y sin prefijo; extensiones exactas', () {
      expect(sameNumber('+593 99 123 4567', '0991234567'), isTrue);
      expect(sameNumber('207', '207'), isTrue);
      expect(sameNumber('207', '1207'), isFalse);
      expect(sameNumber('0991234567', '0991234568'), isFalse);
      expect(sameNumber('', ''), isFalse);
    });
  });

  group('ContactBook', () {
    late Directory dir;
    late ContactBook book;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      dir = await Directory.systemTemp.createTemp('contacts-test');
      book = ContactBook(store: ContactStore(directory: dir));
      await book.load();
    });

    tearDown(() => dir.delete(recursive: true));

    test('añade, busca, edita, marca favorito y borra; persiste', () async {
      final ana = await book.add(' Ana Pérez ', ['207', ' ', '+593 99 123 4567']);
      await book.add('Bruno', ['1003']);
      expect(ana.name, 'Ana Pérez');
      expect(ana.numbers, ['207', '+593 99 123 4567']);
      expect(book.all.map((c) => c.name), ['Ana Pérez', 'Bruno']);

      expect(book.lookup('0991234567')?.name, 'Ana Pérez');
      expect(book.lookup('sip:1003@pbx')?.name, 'Bruno');
      expect(book.lookup('999'), isNull);

      expect(book.search('ana').map((c) => c.name), ['Ana Pérez']);
      expect(book.search('100').map((c) => c.name), ['Bruno']);
      expect(book.search('99 12').map((c) => c.name), ['Ana Pérez']);

      await book.update(ana.copyWith(name: 'Ana P.'));
      await book.setFavorite(book.lookup('207')!, true);
      expect(book.favorites.map((c) => c.name), ['Ana P.']);

      final again = ContactBook(store: ContactStore(directory: dir));
      await again.load();
      expect(again.all.map((c) => c.name), ['Ana P.', 'Bruno']);
      expect(again.favorites.single.name, 'Ana P.');

      await again.delete(again.lookup('1003')!);
      expect(again.all.single.name, 'Ana P.');
    });
  });

  testWidgets('el marcador sugiere contactos y llama al número que coincide', (tester) async {
    SharedPreferences.setMockInitialValues({});
    // E/S real fuera del reloj simulado de testWidgets.
    final book = await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('contacts-test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final book = ContactBook(store: ContactStore(directory: dir));
      await book.load();
      await book.add('Ana Pérez', ['207', '0991234567']);
      return book;
    });

    String? called;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: Scaffold(
          body: Dialer(contacts: book!, onCall: (n) async => called = n),
        ),
      ),
    );

    await tester.tap(find.text('0'));
    await tester.tap(find.text('9'));
    await tester.pump();
    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(find.text('0991234567'), findsOneWidget);

    await tester.tap(find.text('Ana Pérez'));
    await tester.pump();
    expect(called, '0991234567');
  });
}
