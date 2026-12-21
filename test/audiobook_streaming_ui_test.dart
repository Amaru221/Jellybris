import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/MainScreens/continueReadingScreen.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:jellybris/utils/continue_reading.dart';

Entry _audiobook({
  required String id,
  bool downloaded = false,
  int pageNum = 0,
  double progress = 0,
}) =>
    Entry(
      id: id,
      title: 'Audiolibro de prueba',
      description: '',
      imagePath: '',
      releaseDate: '',
      path: 'audio/libro.m4b',
      url: '',
      tags: const [],
      rating: -1,
      downloaded: downloaded,
      type: EntryType.audiobook,
      pageNum: pageNum,
      progress: progress,
    );

Widget _localized(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('es'),
      home: child,
    );

void main() {
  testWidgets('non-downloaded audiobook offers streaming and download',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_localized(InfoScreen(
      entry: _audiobook(id: 'audio-1'),
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('infoPrimaryAction')), findsOneWidget);
    expect(find.text('Escuchar en streaming'), findsOneWidget);
    expect(find.byKey(const Key('infoDownloadAudiobookButton')), findsOneWidget);
    expect(find.text('Descargar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('downloaded audiobook offers local and streaming playback',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_localized(InfoScreen(
      entry: _audiobook(id: 'audio-2', downloaded: true, pageNum: 120000),
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('infoPrimaryAction')), findsOneWidget);
    expect(find.text('Escuchar'), findsOneWidget);
    expect(find.byKey(const Key('infoStreamButton')), findsOneWidget);
    expect(find.text('Reproducir en streaming'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('continue-reading audiobook without download streams',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final audio = _audiobook(
      id: 'audio-continue',
      pageNum: 3600000,
      progress: 18,
    );
    final item = ContinueReadingItem(
      entry: audio,
      progress: 18,
      position: '3600000',
      pageNum: 3600000,
      lastActivity: DateTime.utc(2026, 12, 21, 10),
    );

    await tester.pumpWidget(_localized(ContinueReadingScreen(
      loader: () async => [item],
      triggerSync: false,
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('En streaming'), findsOneWidget);
    expect(find.text('Escuchar en streaming'), findsOneWidget);
    expect(find.byKey(const ValueKey('continueStream-audio-continue')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('continueDownload-audio-continue')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
