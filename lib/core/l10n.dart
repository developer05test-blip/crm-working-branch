import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n_strings.dart';

/// Languages the app can run in. English stays the default.
enum AppLanguage {
  en('English', 'English', Locale('en', 'GB')),
  hi('हिन्दी', 'Hindi', Locale('hi')),
  gu('ગુજરાતી', 'Gujarati', Locale('gu')),
  mr('मराठी', 'Marathi', Locale('mr')),
  ta('தமிழ்', 'Tamil', Locale('ta')),
  te('తెలుగు', 'Telugu', Locale('te')),
  kn('ಕನ್ನಡ', 'Kannada', Locale('kn')),
  ml('മലയാളം', 'Malayalam', Locale('ml')),
  bn('বাংলা', 'Bengali', Locale('bn')),
  pa('ਪੰਜਾਬੀ', 'Punjabi', Locale('pa')),
  or('ଓଡ଼ିଆ', 'Odia', Locale('or')),
  ur('اردو', 'Urdu', Locale('ur'));

  const AppLanguage(this.native, this.english, this.locale);
  final String native;
  final String english;
  final Locale locale;
}

/// Persisted language choice.
class LanguageSettings {
  LanguageSettings._();
  static const _key = 'app_language';
  static AppLanguage current = AppLanguage.en;

  static Future<void> load() async {
    try {
      final v = (await SharedPreferences.getInstance()).getString(_key);
      current = AppLanguage.values.firstWhere(
        (l) => l.name == v,
        orElse: () => AppLanguage.en,
      );
    } catch (_) {}
  }

  static Future<void> save(AppLanguage l) async {
    current = l;
    try {
      (await SharedPreferences.getInstance()).setString(_key, l.name);
    } catch (_) {}
  }
}

final languageProvider = StateProvider<AppLanguage>(
  (ref) => LanguageSettings.current,
);

/// Translate an English UI string into the selected language.
/// Unknown strings fall back to English, so screens can be converted gradually:
/// just replace `'Leads'` with `'Leads'.tr`.
extension TrString on String {
  String get tr {
    final lang = LanguageSettings.current;
    if (lang == AppLanguage.en) return this;
    return translations[lang.name]?[this] ?? this;
  }
}
