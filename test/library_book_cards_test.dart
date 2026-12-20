import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/providers/themeProvider.dart';
import 'package:jellybris/utils/library_grid_metrics.dart';
import 'package:jellybris/widgets/book_cover.dart';
import 'package:jellybris/widgets/library_book_card.dart';

Entry _entry({
  String title = 'La bailarina cuántica',
  String? writer = 'Ada Lovelace',
  double progress = 0,
  bool downloaded = false,
  bool favorited = false,
  String imagePath = '',
  String path = 'books/book.epub',
  String releaseDate = '2024-05-10',
  EntryType type = EntryType.book,
}) {
  return Entry(
    id: 'book-1',
    title: title,
    description: '',
    imagePath: imagePath,
    releaseDate: releaseDate,
    downloaded: downloaded,
    path: path,
    url: 'http://127.0.0.1:8096',
    tags: const [],
    rating: -1,
    progress: progress,
    type: type,
    isFavorited: favorited,
    writer: writer,
  );
}

Widget _wrap(Widget child,
    {double textScale = 1.0, Brightness brightness = Brightness.dark}) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('es'),
    theme: ThemeChangeNotifier.buildTheme(brightness),
    builder: (context, widget) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: widget!,
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('LibraryGridMetrics', () {
    test('keeps 2:3 covers and sensible columns across breakpoints', () {
      for (final width in [
        320.0,
        360.0,
        412.0,
        768.0,
        1024.0,
        1280.0,
        1920.0
      ]) {
        final metrics = LibraryGridMetrics.forWidth(width);
        expect(metrics.columns, greaterThanOrEqualTo(1));
        expect(metrics.tileWidth, greaterThan(60));
        expect(
          metrics.coverWidth / metrics.coverHeight,
          closeTo(LibraryGridMetrics.coverRatio, 0.001),
        );
        expect(metrics.tileHeight, greaterThan(metrics.coverHeight));
        final used = metrics.horizontalPadding * 2 +
            metrics.columns * metrics.tileWidth +
            metrics.spacing * (metrics.columns - 1);
        expect(used, closeTo(width, 0.01));
      }

      expect(LibraryGridMetrics.forWidth(360).columns, 2);
      expect(LibraryGridMetrics.forWidth(768).columns, greaterThanOrEqualTo(3));
      expect(LibraryGridMetrics.forWidth(1280).columns, greaterThan(4));
      expect(LibraryGridMetrics.forWidth(1920).columns, greaterThan(6));
    });

    test('grows tile height when text scale increases', () {
      final normal = LibraryGridMetrics.forWidth(360);
      final large = LibraryGridMetrics.forWidth(360, textScale: 1.3);
      expect(large.tileHeight, greaterThan(normal.tileHeight));
      expect(large.coverHeight, closeTo(normal.coverHeight, 0.001));
    });
  });

  group('Library book card', () {
    for (final width in [320.0, 360.0, 768.0, 1280.0, 1920.0]) {
      for (final textScale in [1.0, 1.3]) {
        testWidgets(
            'renders cover, progress and badges at ${width.toInt()} px, scale $textScale',
            (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });
          final metrics = LibraryGridMetrics.forWidth(
            width,
            textScale: textScale,
          );
          final entry = _entry(
            title:
                'Una historia extraordinariamente larga que debe caber en dos líneas',
            progress: 42,
            downloaded: true,
            favorited: true,
          );
          await tester.pumpWidget(_wrap(
            SizedBox(
              width: metrics.tileWidth,
              height: metrics.tileHeight,
              child: LibraryBookCard(entry: entry),
            ),
            textScale: textScale,
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(BookCover), findsOneWidget);
          expect(find.textContaining('EPUB'), findsWidgets);
          expect(find.text('42%'), findsOneWidget);
          expect(find.textContaining('Ada Lovelace'), findsWidgets);
          expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
          expect(find.byIcon(Icons.offline_pin_rounded), findsOneWidget);
        });
      }
    }

    testWidgets('fallback cover shows the title and format for audiobooks',
        (tester) async {
      final metrics = LibraryGridMetrics.forWidth(360);
      final entry = _entry(
        title: 'Historias para escuchar',
        writer: null,
        imagePath: 'Asset',
        path: 'audio/book',
        type: EntryType.audiobook,
        releaseDate: 'null',
      );
      await tester.pumpWidget(_wrap(
        SizedBox(
          width: metrics.tileWidth,
          height: metrics.tileHeight,
          child: LibraryBookCard(entry: entry),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('AUDIO'), findsWidgets);
      expect(find.text('Audiobook'), findsWidgets);
      expect(find.text('Historias para escuchar'), findsNWidgets(2));
      expect(find.byIcon(Icons.headphones_rounded), findsOneWidget);
    });

    testWidgets('renders folder collections with the same cover card style',
        (tester) async {
      final metrics = LibraryGridMetrics.forWidth(768);
      final entry = _entry(
        title: 'Ciencia ficción',
        writer: null,
        path: '',
        releaseDate: '',
        type: EntryType.folder,
      );
      await tester.pumpWidget(_wrap(
        SizedBox(
          width: metrics.tileWidth,
          height: metrics.tileHeight,
          child: LibraryBookCard(entry: entry),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Collection'), findsWidgets);
      expect(find.byIcon(Icons.folder_rounded), findsWidgets);
    });

    testWidgets('uses writer or year as secondary metadata', (tester) async {
      final metrics = LibraryGridMetrics.forWidth(360);
      final entry = _entry(writer: null, progress: 0);
      await tester.pumpWidget(_wrap(
        SizedBox(
          width: metrics.tileWidth,
          height: metrics.tileHeight,
          child: LibraryBookCard(entry: entry),
        ),
        brightness: Brightness.light,
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('2024'), findsWidgets);
      expect(find.textContaining('%'), findsNothing);
    });
  });
}
