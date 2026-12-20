import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/infoScreen.dart';

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('InfoScreen audiobook actions lay out at ${width.toInt()} px',
        (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final entry = Entry(
        id: 'audio-1',
        title: 'Audiolibro de prueba',
        description: '<style>p{color:#000}</style><p>Una sinopsis legible.</p>',
        imagePath: '',
        releaseDate: '2024',
        downloaded: true,
        path: 'book.m4b',
        url: 'http://127.0.0.1:8096',
        tags: const ['ciencia ficción'],
        rating: 8,
        progress: 42,
        type: EntryType.audiobook,
      );
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: InfoScreen(entry: entry, offline: true),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Escuchar'), findsOneWidget);
      expect(find.text('Descargado'), findsOneWidget);
      expect(find.text('En favoritos'), findsNothing);
      expect(find.text('Añadir a favoritos'), findsOneWidget);
      expect(find.text('Marcar como leído'), findsOneWidget);
      expect(find.text('Eliminar descarga'), findsOneWidget);
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Acerca de este audiolibro'), findsOneWidget);
      expect(find.textContaining('color:#000'), findsNothing);
      expect(find.textContaining('Una sinopsis legible.'), findsOneWidget);
      expect(find.byKey(const Key('infoPrimaryAction')), findsOneWidget);
      expect(find.byKey(const Key('infoDeleteDownloadAction')), findsOneWidget);
    });
  }
}
