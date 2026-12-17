import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Mobile EPUB reader fixes', () {
    late String readerJs;

    setUpAll(() {
      readerJs = File('assets/epub_reader/reader.js')
          .readAsStringSync()
          .replaceAll('\r\n', '\n');
    });

    test('swipe gestures turn pages in both directions', () {
      expect(readerJs, contains('function attachSwipePaging(doc, win)'));
      expect(readerJs, contains('attachSwipePaging(doc, contents.window)'));
      expect(readerJs, contains("doc.addEventListener('touchstart'"));
      expect(readerJs, contains("doc.addEventListener('touchend'"));
      expect(
          readerJs,
          contains(
              'if (dx < 0) {\n        next();\n      } else {\n        prev();\n      }'));
      expect(readerJs, contains('attachSwipePaging(document, window)'));
    });

    test('reading locations are generated so percentage progress advances', () {
      expect(readerJs, contains('await book.locations.generate(1600)'));
      expect(readerJs, contains('book.locations.length() > 0'));
      expect(readerJs, contains('book.locations.percentageFromCfi(cfi)'));
    });

    test('keyboard shortcuts button is removed from reader navbars', () {
      for (final name in [
        'epubReader.dart',
        'legacyEpubReader.dart',
        'pdfReader.dart',
        'cbrCbzReader.dart',
      ]) {
        final source =
            File('lib/screens/readingScreens/$name').readAsStringSync();
        expect(source, isNot(contains('Icons.keyboard_outlined')),
            reason: 'Shortcuts button must not be in $name navbar');
      }
    });

    test('opening an EPUB does not force a synthetic 1% read progress', () {
      final modern =
          File('lib/screens/readingScreens/epubReader.dart').readAsStringSync();
      final legacy = File('lib/screens/readingScreens/legacyEpubReader.dart')
          .readAsStringSync();
      expect(modern, isNot(contains('entry.progress = 1;')));
      expect(legacy, isNot(contains('entry.progress = 1;')));
      expect(legacy, contains('progressPercent: progress * 100'));
    });

    test('reading progress can go backwards when returning to the start', () {
      final modern =
          File('lib/screens/readingScreens/epubReader.dart').readAsStringSync();
      final legacy = File('lib/screens/readingScreens/legacyEpubReader.dart')
          .readAsStringSync();
      expect(modern, isNot(contains('math.max(entry.progress')));
      expect(modern, contains('entry.progress ='));
      expect(modern, contains('(_pendingProgress * 100).clamp(0.0, 100.0)'));
      expect(legacy, isNot(contains('clampedProgress > entry.progress')));
      expect(legacy, contains('entry.progress = progressPercent.clamp'));
    });

    test('readers use the reading progress bar as loading indicator', () {
      for (final name in [
        'epubReader.dart',
        'legacyEpubReader.dart',
        'pdfReader.dart',
        'cbrCbzReader.dart',
        'audiobookReader.dart',
      ]) {
        final source =
            File('lib/screens/readingScreens/$name').readAsStringSync();
        expect(
          source,
          anyOf(contains('loading: _loading'), contains('loading: true')),
          reason: '$name must show the progress bar while loading',
        );
      }
      final bar =
          File('lib/widgets/reader_progress_bar.dart').readAsStringSync();
      expect(bar, contains('this.loading = false'));
      expect(bar, contains('if (widget.loading)'));
      expect(bar, contains('readerProgressBarSweep'));
      final activeEpub =
          File('lib/screens/readingScreens/epubReader.dart').readAsStringSync();
      expect(activeEpub, contains('_contentLoading'));
    });
  });
}
