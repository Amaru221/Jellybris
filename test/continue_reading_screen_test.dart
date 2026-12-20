import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/MainScreens/continueReadingScreen.dart';
import 'package:jellybris/utils/continue_reading.dart';

const _downloadedId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _pendingId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

ContinueReadingItem _item(
  String id,
  String title, {
  required bool downloaded,
  required double progress,
}) {
  return ContinueReadingItem(
    entry: Entry(
      id: id,
      title: title,
      description: '',
      imagePath: '',
      releaseDate: '',
      path: 'books/$title.epub',
      url: '',
      tags: const [],
      rating: -1,
      downloaded: downloaded,
      writer: 'Autora de prueba',
    ),
    progress: progress,
    position: 'cfi',
    pageNum: 2,
    lastActivity: DateTime.utc(2026, 12, 16, 10),
  );
}

void main() {
  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets(
        'shows Continue for downloaded and Download for pending at ${width.toInt()} px',
        (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final items = [
        _item(_downloadedId, 'Libro descargado',
            downloaded: true, progress: 40),
        _item(_pendingId, 'Libro pendiente', downloaded: false, progress: 25),
      ];
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('es'),
        home: ContinueReadingScreen(
          loader: () async => items,
          triggerSync: false,
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.text('Libro descargado'), findsWidgets);
      expect(find.text('Libro pendiente'), findsWidgets);
      expect(find.text('Continuar'), findsOneWidget);
      expect(find.text('Descargar'), findsOneWidget);
      expect(find.text('Descarga Requerida'), findsOneWidget);
      expect(find.byKey(const ValueKey('continueReadingCard-$_downloadedId')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('continueReadingCard-$_pendingId')),
          findsOneWidget);
    });
  }
}
