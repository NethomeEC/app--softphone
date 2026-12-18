import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias de la app que no son de la cuenta SIP.
class AppSettings extends ChangeNotifier {
  static const _kLocale = 'app.locale';
  static const _kBackground = 'app.background';
  static const _kInput = 'audio.input';
  static const _kOutput = 'audio.output';

  /// Idiomas con traducción, en el orden en que se ofrecen.
  static const languages = <String, String>{
    'es': 'Español',
    'en': 'English',
    'pt': 'Português (Brasil)',
    'fr': 'Français',
    'de': 'Deutsch',
    'it': 'Italiano',
  };

  /// null = idioma del sistema.
  String? localeCode;

  /// Android: mantener el registro con la app en segundo plano (servicio en primer plano).
  bool background = !kIsWeb && Platform.isAndroid;

  /// Escritorio: nombre del micrófono y de la salida elegidos (null = los del sistema).
  String? inputDevice;
  String? outputDevice;

  Locale? get locale => localeCode == null ? null : Locale(localeCode!);

  bool get backgroundSupported => !kIsWeb && Platform.isAndroid;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kLocale);
    localeCode = languages.containsKey(code) ? code : null;
    background = backgroundSupported && (prefs.getBool(_kBackground) ?? true);
    inputDevice = prefs.getString(_kInput);
    outputDevice = prefs.getString(_kOutput);
    notifyListeners();
  }

  Future<void> setLocale(String? code) async {
    localeCode = languages.containsKey(code) ? code : null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (localeCode == null) {
      await prefs.remove(_kLocale);
    } else {
      await prefs.setString(_kLocale, localeCode!);
    }
  }

  Future<void> setAudioDevices(String? input, String? output) async {
    inputDevice = input;
    outputDevice = output;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    for (final (key, value) in [(_kInput, input), (_kOutput, output)]) {
      if (value == null) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, value);
      }
    }
  }

  Future<void> setBackground(bool enabled) async {
    background = backgroundSupported && enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kBackground, background);
  }
}
