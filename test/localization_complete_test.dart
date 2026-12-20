import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/screens/offlineBookReader.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every locale ARB has all keys with non-empty values', () {
    final dir = Directory('lib/l10n');
    final en = jsonDecode(File(p.join(dir.path, 'app_en.arb')).readAsStringSync())
        as Map<String, dynamic>;
    final enKeys = en.keys.where((k) => !k.startsWith('@')).toList();
    expect(enKeys.length, greaterThanOrEqualTo(300));

    for (final entity in dir.listSync().whereType<File>()) {
      if (!entity.path.endsWith('.arb')) continue;
      final json =
          jsonDecode(entity.readAsStringSync()) as Map<String, dynamic>;
      final keys = json.keys.where((k) => !k.startsWith('@')).toSet();
      final missing = enKeys.where((k) => !keys.contains(k)).toList();
      expect(missing, isEmpty,
          reason: '${p.basename(entity.path)} is missing $missing');
      for (final key in enKeys) {
        final value = json[key];
        expect(value, isA<String>(),
            reason: '${p.basename(entity.path)} key $key is not a string');
        expect((value as String).isNotEmpty, isTrue,
            reason: '${p.basename(entity.path)} key $key is empty');
      }
    }
  });

  test('generated localizations load for es, en and another locale', () {
    final es = lookupAppLocalizations(const Locale('es'));
    final en = lookupAppLocalizations(const Locale('en'));
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(es.actionRetry, 'Reintentar');
    expect(en.actionRetry, 'Retry');
    expect(fr.actionRetry, isNotEmpty);
    expect(es.profilesTitle, 'Perfiles');
    expect(en.profilesTitle, 'Profiles');
    expect(es.removeProfileConfirm('Alice'), contains('Alice'));
    expect(en.removeProfileConfirm('Alice'), contains('Alice'));
  });

  testWidgets('offline reader renders localized text in es, en and fr',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();

    for (final code in ['es', 'en', 'fr']) {
      final locale = Locale(code);
      final l = lookupAppLocalizations(locale);
      final controller = StreamController<List<ConnectivityResult>>.broadcast();
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OfflineBookReader(
          prefs: prefs,
          contentLoader: () async => (<Entry>[], <Folder>[]),
          connectivityStream: controller.stream,
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text(l.noContent), findsOneWidget,
          reason: 'locale $code should show its localized noContent');
      await tester.pumpWidget(const SizedBox.shrink());
      await controller.close();
    }
    expect(tester.takeException(), isNull);
  });
}
