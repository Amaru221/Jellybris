// Locale provider. A null locale means "follow the Windows/OS language".

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocaleChangeNotifier extends ChangeNotifier {
  LocaleChangeNotifier(BuildContext context, SharedPreferences prefs) {
    final saved = prefs.getString('localeString');
    if (saved != null && saved.isNotEmpty && saved != 'system') {
      _locale = Locale(saved);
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
      _locale = Locale(localeString);
    }
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('localeString', localeString);
    });
    notifyListeners();
  }
}
