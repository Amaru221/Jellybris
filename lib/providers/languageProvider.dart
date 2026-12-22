// Locale provider. A null locale means "follow the Windows/OS language".

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Locale _parseLocale(String value) {
  final parts = value.replaceAll('-', '_').split('_');
  if (parts.length >= 2 && parts[1].isNotEmpty) {
    return Locale(parts[0], parts[1]);
  }
  return Locale(parts[0]);
}

class LocaleChangeNotifier extends ChangeNotifier {
  LocaleChangeNotifier(BuildContext? context, SharedPreferences prefs) {
    final saved = prefs.getString('localeString');
    if (saved != null && saved.isNotEmpty && saved != 'system') {
      _locale = _parseLocale(saved);
    } else {
      _locale = null;
    }
  }

  Locale? _locale;

  /// Null lets MaterialApp resolve the system locale.
  Locale? get locale => _locale;

  set setLocale(String localeString) {
    if (localeString.isEmpty || localeString == 'system') {
      _locale = null;
    } else {
      _locale = _parseLocale(localeString);
    }
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('localeString', localeString);
    });
    notifyListeners();
  }
}
