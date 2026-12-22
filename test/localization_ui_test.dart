import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/providers/languageProvider.dart';
import 'package:jellybris/screens/EditScreen.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Entry _entry({
  bool downloaded = false,
  double progress = 0,
  EntryType type = EntryType.book,
}) {
  return Entry(
    id: 'book-1',
    title: 'La bailarina cuántica',
    description: 'Una novela de prueba con **markdown**.',
    imagePath: '',
    releaseDate: '2024-05-10',
    downloaded: downloaded,
    path: 'book.epub',
    url: 'http://127.0.0.1:8096',
    tags: const ['fantasía', 'clásico'],
    rating: 8,
    progress: progress,
    type: type,
  );
}

Widget _localizedEs(Widget child) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('es'),
    home: child,
  );
}

void main() {
  test('Spanish localizations contain the translated UI strings', () async {
    final es = await AppLocalizations.delegate.load(const Locale('es'));
    expect(es.continueReading, 'Continuar Leyendo');
    expect(es.continueAction, 'Continuar');
    expect(es.listen, 'Escuchar');
    expect(es.favorite, 'Añadir a favoritos');
    expect(es.favorited, 'En favoritos');
    expect(es.markAsRead, 'Marcar como leído');
    expect(es.readCompleted, 'Leído');
    expect(es.availableOffline, 'Disponible sin conexión');
    expect(es.percentRead(99), '99% leído');
    expect(es.aboutThisBook, 'Acerca de este libro');
    expect(es.aboutThisAudiobook, 'Acerca de este audiolibro');
    expect(es.title, 'Título');
    expect(es.tags, 'Etiquetas');
    expect(es.addTag, 'Añadir una etiqueta');
    expect(es.releaseDateTitle, 'Fecha de publicación');
    expect(es.preview, 'Vista previa');
    expect(es.saveToDevice, 'Guardar en el dispositivo');
    expect(es.saveToServer, 'Guardar en el servidor');
    expect(es.inProgress, 'En progreso');
    expect(es.savedPosition('2h 5m'), 'Posición guardada: 2h 5m');
    expect(es.downloadedBooksHere, contains('aparecerán aquí'));
    expect(es.pageTransition, 'Transición de página');
    expect(es.pageTransitionDisabled, 'Desactivada');
    expect(es.pageTransitionSlide, 'Deslizar');
    expect(es.pageTransitionTurn, 'Giro 3D de página');
    expect(es.pageTransitionSubtitle, contains('CBZ/CBR'));
    expect(es.loginTagline, contains('\n'));
    expect(es.loginTagline, isNot(contains('\\n')));
    expect(es.systemDefault, 'Predeterminado del sistema');
  });

  test('regional locale strings parse into language and country codes',
      () async {
    SharedPreferences.setMockInitialValues({'localeString': 'pt_BR'});
    final prefs = await SharedPreferences.getInstance();
    final notifier = LocaleChangeNotifier(null, prefs);
    expect(notifier.locale, const Locale('pt', 'BR'));
    notifier.setLocale = 'es_US';
    expect(notifier.locale, const Locale('es', 'US'));
    notifier.dispose();
  });

  testWidgets('EditScreen shows Spanish labels in edit and preview modes',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_localizedEs(EditScreen(entry: _entry())));
    await tester.pumpAndSettle();

    expect(find.text('Título'), findsOneWidget);
    expect(find.text('Fecha de publicación: '), findsOneWidget);
    expect(find.text('Valoración: '), findsOneWidget);
    expect(find.text('Descripción: '), findsOneWidget);
    expect(find.text('Etiquetas'), findsOneWidget);
    expect(find.text('Añadir una etiqueta'), findsOneWidget);
    expect(find.text('Guardar en el dispositivo'), findsOneWidget);
    expect(find.text('Guardar en el servidor'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.visibility));
    await tester.pumpAndSettle();
    expect(find.text('Vista previa'), findsOneWidget);
    expect(find.byTooltip('Editar'), findsOneWidget);
    expect(find.text('Etiquetas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('InfoScreen shows Spanish labels and progress', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_localizedEs(InfoScreen(
      entry: _entry(downloaded: true, progress: 99),
      offline: true,
    )));
    await tester.pumpAndSettle();

    expect(find.text('Disponible sin conexión'), findsOneWidget);
    expect(find.text('99% leído'), findsOneWidget);
    expect(find.text('Leer'), findsOneWidget);
    expect(find.text('Descargado'), findsOneWidget);
    expect(find.text('Añadir a favoritos'), findsOneWidget);
    expect(find.text('Marcar como leído'), findsOneWidget);
    expect(find.text('Eliminar descarga'), findsOneWidget);
    expect(find.text('Acerca de este libro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
