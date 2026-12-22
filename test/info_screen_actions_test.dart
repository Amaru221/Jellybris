import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:jellybris/services/reading_sync_controller.dart';

class _RecordingSyncController extends ReadingSyncController {
  _RecordingSyncController()
      : super(
          runtimeFactory: () async => null,
          onlineStreamFactory: () => const Stream<bool>.empty(),
        );

  double? percentage;
  bool? isFinished;
  String? position;
  bool? preserveMetadata;
  bool? trackAchievements;

  @override
  Future<void> onProgressChanged({
    required String itemId,
    required double percentage,
    String position = '',
    bool isFinished = false,
    int currentPage = 0,
    int totalPages = 0,
    int chapterIndex = 0,
    String chapterTitle = '',
    int pageInChapter = 0,
    int totalPagesInChapter = 0,
    bool preserveMetadata = false,
    bool trackAchievements = true,
  }) async {
    this.percentage = percentage;
    this.isFinished = isFinished;
    this.position = position;
    this.preserveMetadata = preserveMetadata;
    this.trackAchievements = trackAchievements;
  }
}

void main() {
  testWidgets('mark as read queues synced progress and preserves position',
      (tester) async {
    final syncController = _RecordingSyncController();
    addTearDown(syncController.dispose);
    final entry = Entry(
      id: 'book-1',
      title: '1984',
      description: '',
      imagePath: '',
      releaseDate: '',
      downloaded: true,
      path: 'book.epub',
      url: 'http://127.0.0.1:8096',
      tags: const [],
      rating: -1,
      progress: 16.6,
      pageNum: 5,
      epubCfi: 'epubcfi(/6/20!/4/2/1:0)',
      type: EntryType.book,
    );
    await tester.pumpWidget(MaterialApp(
      home: InfoScreen(
        entry: entry,
        offline: true,
        syncController: syncController,
      ),
    ));
    await tester.pump();

    await tester.tap(find.byKey(const Key('infoReadAction')));
    await tester.pump();
    expect(entry.progress, 100);
    expect(syncController.percentage, 100);
    expect(syncController.isFinished, isTrue);
    expect(syncController.position, 'epubcfi(/6/20!/4/2/1:0)');
    expect(syncController.preserveMetadata, isTrue);
    expect(syncController.trackAchievements, isFalse);

    await tester.tap(find.byKey(const Key('infoReadAction')));
    await tester.pump();
    expect(entry.progress, 0);
    expect(syncController.percentage, 0);
    expect(syncController.isFinished, isFalse);
    expect(syncController.position, 'epubcfi(/6/20!/4/2/1:0)');
  });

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
      expect(find.text('Marcar como escuchado'), findsOneWidget);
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
