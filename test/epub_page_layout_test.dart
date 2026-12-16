import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/epub_page_layout.dart';

void main() {
  group('EPUB page layout preference', () {
    test('defaults to single page and parses double page', () {
      expect(parseEpubPageLayout(null), EpubPageLayout.single);
      expect(parseEpubPageLayout('unknown'), EpubPageLayout.single);
      expect(
          parseEpubPageLayout(epubPageLayoutSingleValue), EpubPageLayout.single);
      expect(
          parseEpubPageLayout(epubPageLayoutDoubleValue), EpubPageLayout.doublePage);
    });

    test('serializes layout values', () {
      expect(epubPageLayoutValue(EpubPageLayout.single), 'single');
      expect(epubPageLayoutValue(EpubPageLayout.doublePage), 'double');
      expect(epubPageLayoutPreference, 'epubPageLayout');
    });
  });

  group('EPUB reader double-page support', () {
    late String readerJs;
    late String readerCss;

    setUpAll(() {
      readerJs = File('assets/epub_reader/reader.js').readAsStringSync();
      readerCss = File('assets/epub_reader/reader.css').readAsStringSync();
    });

    test('Epub.js renders paginated single or double spread', () {
      expect(readerJs, contains("spread: doublePage ? 'auto' : 'none'"));
      expect(readerJs, contains('minSpreadWidth: 600'));
      expect(readerJs, contains('setDoublePage: setDoublePage'));
      expect(readerJs, contains("rendition.spread(on ? 'auto' : 'none', 600)"));
      expect(readerJs, contains("document.body.classList.toggle('jb-spread-double', on)"));
    });

    test('double-page mode widens the viewer and returns to 800 px single',
        () {
      expect(readerCss, contains('max-width: 800px'));
      expect(readerCss, contains('body.jb-spread-double #viewer'));
      expect(readerCss, contains('max-width: 1200px'));
    });
  });
}
