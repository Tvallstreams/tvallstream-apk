// language_controller.dart - BUILD 228 WINDOWS

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageController extends ChangeNotifier {
  static const String _storageKey = 'app_language';

  static const Map<String, String> languages = {
    'pt': 'Português (Portugal)',
    'en': 'English',
    'es': 'Español',
    'fr': 'Français',
    'de': 'Deutsch',
    'it': 'Italiano',
    'nl': 'Nederlands',
    'pt_BR': 'Português (Brasil)',
  };

  String _language = 'en';

  String get language => _language;

  Locale get locale {
    if (_language == 'pt_BR') {
      return const Locale('pt', 'BR');
    }

    return Locale(_language);
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_storageKey);

    if (saved != null && languages.containsKey(saved)) {
      _language = saved;
    } else {
      final systemLocale =
          WidgetsBinding.instance.platformDispatcher.locale;

      if (systemLocale.languageCode == 'pt' &&
          systemLocale.countryCode == 'BR') {
        _language = 'pt_BR';
      } else if (
          languages.containsKey(systemLocale.languageCode)) {
        _language = systemLocale.languageCode;
      } else {
        _language = 'en';
      }
    }

    notifyListeners();
  }

  Future<void> setLanguage(String value) async {
    if (!languages.containsKey(value)) return;

    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(_storageKey, value);

    if (!saved) {
      throw StateError('Unable to save language');
    }

    _language = value;
    notifyListeners();
  }
}

final languageController = LanguageController();
