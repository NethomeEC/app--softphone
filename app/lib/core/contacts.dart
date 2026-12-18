import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ContactSource {
  /// Guardado por LibreVoice (se puede editar).
  local,

  /// Agenda del sistema (sólo lectura).
  device,
}

/// Un contacto de la agenda propia o del sistema.
class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.numbers,
    this.source = ContactSource.local,
    this.favorite = false,
  });

  final String id;
  final String name;

  /// Extensiones, números o URIs SIP que se pueden marcar.
  final List<String> numbers;
  final ContactSource source;
  final bool favorite;

  bool get editable => source == ContactSource.local;

  /// Clave única entre fuentes (los ids del sistema y los propios pueden coincidir).
  String get key => '${source.name}:$id';

  Contact copyWith({String? name, List<String>? numbers, bool? favorite}) => Contact(
    id: id,
    name: name ?? this.name,
    numbers: numbers ?? this.numbers,
    source: source,
    favorite: favorite ?? this.favorite,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'numbers': numbers,
    if (favorite) 'favorite': true,
  };

  static Contact? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    final numbers = json['numbers'];
    if (id is! String || name is! String || numbers is! List) return null;
    return Contact(
      id: id,
      name: name,
      numbers: [
        for (final n in numbers)
          if (n is String && n.trim().isNotEmpty) n.trim(),
      ],
      favorite: json['favorite'] == true,
    );
  }
}

/// Clave para comparar números: sólo dígitos (y `*`/`#`), o el usuario de un URI SIP en
/// minúsculas si tiene letras. Vacía si no hay nada comparable.
String numberKey(String number) {
  var n = number.trim().toLowerCase();
  if (n.startsWith('sip:') || n.startsWith('sips:')) n = n.substring(n.indexOf(':') + 1);
  final at = n.indexOf('@');
  if (at >= 0) n = n.substring(0, at);
  if (RegExp(r'[a-z]').hasMatch(n)) return n;
  return n.replaceAll(RegExp(r'[^0-9*#]'), '');
}

/// Mismo número aunque uno lleve prefijo internacional o de operador: iguales, o con al menos
/// 8 dígitos y los últimos 8 coinciden. Las extensiones cortas sólo coinciden exactas.
bool sameNumber(String a, String b) {
  final ka = numberKey(a), kb = numberKey(b);
  if (ka.isEmpty || kb.isEmpty) return false;
  if (ka == kb) return true;
  if (ka.length < 8 || kb.length < 8) return false;
  return ka.substring(ka.length - 8) == kb.substring(kb.length - 8);
}

/// Agenda propia en un JSON local (nunca sale del dispositivo).
class ContactStore {
  ContactStore({Directory? directory})
    : _directory = directory; // ignore: prefer_initializing_formals

  Directory? _directory;

  Future<File> _file() async {
    _directory ??= await getApplicationSupportDirectory();
    return File('${_directory!.path}/contacts.json');
  }

  Future<List<Contact>> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return [];
      final data = jsonDecode(await file.readAsString());
      if (data is! List) return [];
      return data.map(Contact.fromJson).whereType<Contact>().toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> save(List<Contact> contacts) async {
    final file = await _file();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode([for (final c in contacts) c.toJson()]), flush: true);
    await tmp.rename(file.path);
  }
}

/// Contactos del sistema (Android, iOS, macOS), sólo lectura.
class DeviceContacts {
  const DeviceContacts();

  bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

  Future<bool> hasPermission() async =>
      supported && await fc.FlutterContacts.permissions.has(fc.PermissionType.read);

  Future<bool> requestPermission() async {
    if (!supported) return false;
    final s = await fc.FlutterContacts.permissions.request(fc.PermissionType.read);
    return s == fc.PermissionStatus.granted || s == fc.PermissionStatus.limited;
  }

  Future<List<Contact>> load() async {
    final all = await fc.FlutterContacts.getAll(properties: {fc.ContactProperty.phone});
    return [
      for (final c in all)
        if (c.id != null && c.phones.isNotEmpty)
          Contact(
            id: c.id!,
            name: (c.displayName ?? '').trim().isEmpty ? c.phones.first.number : c.displayName!,
            numbers: [for (final p in c.phones) p.number.trim()],
            source: ContactSource.device,
          ),
    ];
  }
}

/// Agenda: contactos propios y, si el usuario lo permite, los del sistema.
class ContactBook extends ChangeNotifier {
  ContactBook({ContactStore? store, DeviceContacts? device})
    : store = store ?? ContactStore(),
      device = device ?? const DeviceContacts();

  static const _kDevice = 'contacts.device';
  static const _kDeviceFavorites = 'contacts.deviceFavorites';
  static const _kDevicePromptDismissed = 'contacts.devicePromptDismissed';

  final ContactStore store;
  final DeviceContacts device;

  List<Contact> _local = [];
  List<Contact> _device = [];
  Set<String> _deviceFavorites = {};

  /// Mostrar los contactos del sistema (el usuario lo activó y dio permiso).
  bool deviceEnabled = false;

  /// El usuario cerró la invitación a mostrar los contactos del sistema (sigue en Ajustes).
  bool devicePromptDismissed = false;

  /// Todos, ordenados por nombre.
  List<Contact> get all => [..._local, ..._device]..sort(_byName);

  List<Contact> get favorites => all.where((c) => c.favorite).toList();

  static int _byName(Contact a, Contact b) => a.name.toLowerCase().compareTo(b.name.toLowerCase());

  Future<void> load() async {
    try {
      _local = await store.load();
    } catch (e) {
      debugPrint('contacts: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    _deviceFavorites = (prefs.getStringList(_kDeviceFavorites) ?? const []).toSet();
    devicePromptDismissed = prefs.getBool(_kDevicePromptDismissed) ?? false;
    deviceEnabled = (prefs.getBool(_kDevice) ?? false) && await device.hasPermission();
    notifyListeners();
    if (deviceEnabled) await reloadDevice();
  }

  /// Activa o desactiva los contactos del sistema. Al activar pide el permiso; devuelve
  /// false si el usuario lo deniega.
  Future<bool> setDeviceEnabled(bool enabled) async {
    if (enabled && !await device.hasPermission() && !await device.requestPermission()) {
      return false;
    }
    deviceEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDevice, enabled);
    if (enabled) {
      await reloadDevice();
    } else {
      _device = [];
      notifyListeners();
    }
    return true;
  }

  Future<void> dismissDevicePrompt() async {
    devicePromptDismissed = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDevicePromptDismissed, true);
  }

  Future<void> reloadDevice() async {
    if (!deviceEnabled) return;
    try {
      _device = [
        for (final c in await device.load())
          _deviceFavorites.contains(c.id) ? c.copyWith(favorite: true) : c,
      ];
    } catch (e) {
      debugPrint('device contacts: $e');
      _device = [];
    }
    notifyListeners();
  }

  /// Contacto que tiene este número (o null).
  Contact? lookup(String number) {
    if (numberKey(number).isEmpty) return null;
    for (final c in _local) {
      if (c.numbers.any((n) => sameNumber(n, number))) return c;
    }
    for (final c in _device) {
      if (c.numbers.any((n) => sameNumber(n, number))) return c;
    }
    return null;
  }

  /// Contactos cuyo nombre o número contiene [query] (sin distinguir mayúsculas ni
  /// separadores en los números).
  List<Contact> search(String query, {int? limit}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return limit == null ? all : all.take(limit).toList();
    final digits = q.replaceAll(RegExp(r'[^0-9*#]'), '');
    final out = <Contact>[];
    for (final c in all) {
      final byName = c.name.toLowerCase().contains(q);
      final byNumber = digits.isNotEmpty && c.numbers.any((n) => numberKey(n).contains(digits));
      if (byName || byNumber) {
        out.add(c);
        if (limit != null && out.length >= limit) break;
      }
    }
    return out;
  }

  static String _newId() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Future<Contact> add(String name, List<String> numbers) async {
    final c = Contact(id: _newId(), name: name.trim(), numbers: _clean(numbers));
    _local = [..._local, c];
    await _saveLocal();
    return c;
  }

  Future<void> update(Contact contact) async {
    if (!contact.editable) return;
    _local = [
      for (final c in _local)
        if (c.id == contact.id)
          contact.copyWith(name: contact.name.trim(), numbers: _clean(contact.numbers))
        else
          c,
    ];
    await _saveLocal();
  }

  Future<void> delete(Contact contact) async {
    if (!contact.editable) return;
    _local = _local.where((c) => c.id != contact.id).toList();
    await _saveLocal();
  }

  Future<void> setFavorite(Contact contact, bool favorite) async {
    if (contact.editable) {
      await update(contact.copyWith(favorite: favorite));
      return;
    }
    favorite ? _deviceFavorites.add(contact.id) : _deviceFavorites.remove(contact.id);
    _device = [for (final c in _device) c.id == contact.id ? c.copyWith(favorite: favorite) : c];
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kDeviceFavorites, _deviceFavorites.toList());
  }

  static List<String> _clean(List<String> numbers) => [
    for (final n in numbers)
      if (n.trim().isNotEmpty) n.trim(),
  ];

  Future<void> _saveLocal() async {
    notifyListeners();
    await store.save(_local);
  }
}
