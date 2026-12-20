import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/reading_lookup_service.dart';
import 'package:jellybris/widgets/lookup_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/l10n/app_localizations.dart';

class _FakeLookupService extends ReadingLookupService {
  LookupResult? result;
  LookupException? error;
  int calls = 0;

  _FakeLookupService({this.result, this.error});

  @override
  Future<LookupResult> execute(
      LookupAction action, String rawQuery, LookupSettings settings) async {
    calls++;
    final err = error;
    if (err != null) throw err;
    return result!;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows translation result and settings languages', (
    tester,
  ) async {
    final service = _FakeLookupService(
      result: const LookupResult(
        action: LookupAction.translate,
        query: 'Hola mundo',
        title: 'es → en',
        translation: 'Hello world',
        entries: [LookupEntry(heading: 'hola', body: 'hello')],
      ),
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: LookupDialog(
          action: LookupAction.translate,
          query: 'Hola mundo',
          service: service,
          settings: const LookupSettings(),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('lookupDialog')), findsOneWidget);
    expect(find.byKey(const Key('lookupSourceLanguage')), findsOneWidget);
    expect(find.byKey(const Key('lookupTargetLanguage')), findsOneWidget);
    expect(find.byKey(const Key('lookupTranslationResult')), findsOneWidget);
    expect(find.text('Hello world'), findsOneWidget);
    expect(find.text('hola'), findsOneWidget);
    expect(find.text('Servicios externos'), findsOneWidget);
    expect(find.textContaining('Solo se envía el texto seleccionado'),
        findsOneWidget);
    expect(service.calls, 1);
  });

  testWidgets('shows definition entries and wikipedia extract', (
    tester,
  ) async {
    final defineService = _FakeLookupService(
      result: const LookupResult(
        action: LookupAction.define,
        query: 'book',
        title: 'book',
        subtitle: '/bʊk/',
        entries: [
          LookupEntry(
            heading: 'noun',
            body: 'A written work.',
            example: 'I read a book.',
          )
        ],
      ),
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: LookupDialog(
          action: LookupAction.define,
          query: 'book',
          service: defineService,
          settings: const LookupSettings(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lookupDictionaryLanguage')), findsOneWidget);
    expect(find.byKey(const Key('lookupDefinitionResult')), findsOneWidget);
    expect(find.text('A written work.'), findsOneWidget);
    expect(find.textContaining('I read a book.'), findsOneWidget);

    final wikiService = _FakeLookupService(
      result: const LookupResult(
        action: LookupAction.wikipedia,
        query: 'quijote',
        title: 'Quijote',
        subtitle: 'Novela de Cervantes',
        extract: 'Don Quijote de la Mancha es una novela.',
        articleUrl: 'https://es.wikipedia.org/wiki/Quijote',
      ),
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: LookupDialog(
          key: const ValueKey('wiki-dialog'),
          action: LookupAction.wikipedia,
          query: 'quijote',
          service: wikiService,
          settings: const LookupSettings(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lookupWikipediaLanguage')), findsOneWidget);
    expect(find.byKey(const Key('lookupWikipediaResult')), findsOneWidget);
    expect(find.text('Don Quijote de la Mancha es una novela.'),
        findsOneWidget);
    expect(find.byKey(const Key('lookupOpenWikipedia')), findsOneWidget);
  });

  testWidgets('offline error offers retry and shows result after retry', (
    tester,
  ) async {
    final service = _FakeLookupService(
      error: const LookupException(
        'Sin conexión a Internet. Esta función necesita red; puedes seguir leyendo sin conexión.',
        offline: true,
      ),
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: LookupDialog(
          action: LookupAction.translate,
          query: 'hola',
          service: service,
          settings: const LookupSettings(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lookupError')), findsOneWidget);
    expect(find.textContaining('Sin conexión'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);

    service.error = null;
    service.result = const LookupResult(
      action: LookupAction.translate,
      query: 'hola',
      translation: 'hello',
    );
    await tester.tap(find.byKey(const Key('lookupRetryButton')));
    await tester.pumpAndSettle();
    expect(find.text('hello'), findsOneWidget);
    expect(service.calls, 2);
  });

  testWidgets('disabled external services show message and can be enabled', (
    tester,
  ) async {
    final service = _FakeLookupService(
      result: const LookupResult(
        action: LookupAction.translate,
        query: 'hola',
        translation: 'hello',
      ),
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: LookupDialog(
          action: LookupAction.translate,
          query: 'hola',
          service: service,
          settings: const LookupSettings(externalServicesEnabled: false),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('desactivados'), findsOneWidget);
    expect(find.byKey(const Key('lookupEnableExternal')), findsOneWidget);
    expect(service.calls, 0);

    await tester.tap(find.byKey(const Key('lookupEnableExternal')));
    await tester.pumpAndSettle();
    expect(find.text('hello'), findsOneWidget);
    expect(service.calls, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(lookupExternalEnabledPreference), true);
  });

  testWidgets('privacy switch can disable external services from the dialog', (
    tester,
  ) async {
    final service = _FakeLookupService(
      result: const LookupResult(
        action: LookupAction.translate,
        query: 'hola',
        translation: 'hello',
      ),
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: LookupDialog(
          action: LookupAction.translate,
          query: 'hola',
          service: service,
          settings: const LookupSettings(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final switchFinder = find.descendant(
      of: find.byKey(const Key('lookupExternalSwitch')),
      matching: find.byType(Switch),
    );
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(find.textContaining('desactivados'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(lookupExternalEnabledPreference), false);
  });

  test('selection actions expose the three required labels', () {
    expect(lookupSelectionActions.map((a) => a.label).toList(), [
      'Definir',
      'Traducir',
      'Buscar en Wikipedia',
    ]);
  });
}
