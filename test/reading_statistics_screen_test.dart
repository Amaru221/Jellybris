import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/screens/reading_statistics_screen.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_sync_controller.dart';

const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

ReadingStatisticsDto _stats() => ReadingStatisticsDto(
      totalReadingSeconds: 3900,
      totalSessions: 6,
      booksFinished: 2,
      activeDays: 4,
      dailyAverageSeconds: 975,
      currentStreakDays: 3,
      longestStreakDays: 5,
      last30Days: [
        for (var day = 1; day <= 30; day++)
          DailyReadingStatisticsDto(
            date: DateTime.utc(2026, 11, 17 + day),
            readingSeconds: day == 30 ? 300 : (day.isEven ? 60 : 0),
            sessions: day == 30 ? 2 : (day.isEven ? 1 : 0),
          ),
      ],
      timePerBook: const [
        BookReadingTimeDto(itemId: _item, readingSeconds: 3600, sessions: 3),
        BookReadingTimeDto(
          itemId: 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
          readingSeconds: 300,
          sessions: 1,
        ),
      ],
    );

void main() {
  testWidgets('resolves compact local Entry ids for canonical stats ids',
      (tester) async {
    const compact = '674cc42d7d8c239714ccf21ef82cf83b';
    const dashed = '674cc42d-7d8c-2397-14cc-f21ef82cf83b';
    final entry = Entry(
      id: compact,
      title: '1984',
      description: '',
      imagePath: '',
      releaseDate: '',
      path: '',
      url: '',
      tags: const [],
      rating: 0,
      downloaded: true,
      folderPath: '',
      filePath: '',
    );
    final controller = ReadingSyncController(runtimeFactory: () async => null);
    addTearDown(controller.dispose);

    await tester.pumpWidget(MaterialApp(
      home: ReadingStatisticsScreen(
        controller: controller,
        statisticsLoader: () async => ReadingStatisticsDto(
          timePerBook: const [
            BookReadingTimeDto(
              itemId: dashed,
              readingSeconds: 600,
              sessions: 1,
            ),
          ],
        ),
        bookTitlesLoader: () async => buildBookTitleIndex([entry]),
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('1984'), findsOneWidget);
    expect(find.textContaining('Libro '), findsNothing);
    expect(find.text(dashed), findsNothing);
  });

  testWidgets('renders reading statistics and sync banner', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = ReadingSyncController(runtimeFactory: () async => null);
    addTearDown(controller.dispose);

    await tester.pumpWidget(MaterialApp(
      home: ReadingStatisticsScreen(
        controller: controller,
        statisticsLoader: () async => _stats(),
        bookTitlesLoader: () async => {
          _item: 'La bailarina cuantica',
          'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb': 'Cuento corto',
        },
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('readingSyncStatusBanner')), findsOneWidget);
    expect(find.text('Tiempo total'), findsOneWidget);
    expect(find.text('1 h 5 min'), findsOneWidget);
    expect(find.text('Sesiones'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('Libros terminados'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Media diaria'), findsOneWidget);
    expect(find.text('16 min'), findsOneWidget);
    expect(find.text('Racha actual'), findsOneWidget);
    expect(find.text('3 días'), findsOneWidget);
    expect(find.text('Racha más larga'), findsOneWidget);
    expect(find.text('5 días'), findsOneWidget);
    expect(find.byKey(const Key('readingStatsLast30Days')), findsOneWidget);
    expect(find.byKey(const Key('readingStatsTimePerBook')), findsOneWidget);
    expect(find.text('La bailarina cuantica'), findsOneWidget);
    expect(find.text('Cuento corto'), findsOneWidget);
    expect(find.text(_item), findsNothing);
    expect(find.text('1 h'), findsOneWidget);
    expect(find.text('3 sesiones'), findsOneWidget);
    expect(find.text('1 sesión'), findsOneWidget);
  });

  testWidgets('shows degraded plugin-unavailable state and retries',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = ReadingSyncController(runtimeFactory: () async => null);
    addTearDown(controller.dispose);
    var attempts = 0;

    await tester.pumpWidget(MaterialApp(
      home: ReadingStatisticsScreen(
        controller: controller,
        statisticsLoader: () async {
          attempts++;
          if (attempts == 1) {
            throw const AnnotationApiException(
              'plugin missing',
              kind: AnnotationApiErrorKind.pluginUnavailable,
              statusCode: 404,
            );
          }
          return _stats();
        },
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('readingStatsErrorCard')), findsOneWidget);
    expect(find.text('Sincronización no disponible'), findsOneWidget);
    expect(
      find.textContaining('plugin Jellybris'),
      findsWidgets,
    );
    expect(find.byKey(const Key('readingStatsRetryButton')), findsOneWidget);

    await tester.tap(find.byKey(const Key('readingStatsRetryButton')));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.byKey(const Key('readingStatsErrorCard')), findsNothing);
    expect(find.text('Tiempo total'), findsOneWidget);
    expect(find.byKey(const Key('readerProgressBar')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('formatReadingDuration formats seconds, minutes and hours', () {
    expect(formatReadingDuration(0), '0 s');
    expect(formatReadingDuration(45), '45 s');
    expect(formatReadingDuration(60), '1 min');
    expect(formatReadingDuration(975), '16 min');
    expect(formatReadingDuration(3600), '1 h');
    expect(formatReadingDuration(3900), '1 h 5 min');
  });
}
