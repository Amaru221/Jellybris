import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Level 1 page transition integration', () {
    test('CBZ/CBR uses snapshot host, skips zoom and commits at animation end',
        () {
      final source =
          File('lib/screens/readingScreens/cbrCbzReader.dart').readAsStringSync();
      expect(source, contains('PageTurnHost('));
      expect(source, contains('_pageTurnHostController.play('));
      expect(source, contains('_pageTurnActive'));
      expect(source, contains('onCommitted:'));
      expect(source, contains('_scale <= 1.01'));
      expect(source, contains('shouldReducePageMotion(context)'));
      expect(source, contains('PageTransitionMode.disabled'));
      expect(source, contains('rtl: _isRtl'));
      expect(source, contains('await precacheImage('));
      expect(source, contains('_commitPageChange(target)'));
      expect(source, isNot(contains('animateToPage(')));
    });

    test('PDF uses host, fast TTS turns, skips zoom/pan and keeps overlays on '
        'destination page', () {
      final source =
          File('lib/screens/readingScreens/pdfReader.dart').readAsStringSync();
      expect(source, contains('PageTurnHost('));
      expect(source, contains('_pageTurnHostController.play('));
      expect(source, contains('_ttsAutoPageTurn = true'));
      expect(source, contains('fast: useFast'));
      expect(source, contains('currentZoom > 1.02'));
      expect(source, contains('_pageTransitionActive'));
      expect(source, contains('onCommitted:'));
      expect(source, contains('_commitPage(target)'));
      expect(source, contains('_prefetchPdfRawAround(pageNumber)'));
      expect(source, contains('shouldReducePageMotion(context)'));
      // The destination highlight is painted by the destination page overlay
      // after _goTo commits, never captured into the outgoing snapshot.
      final goToIndex = source.indexOf('Future<void> _goTo(');
      final highlightIndex = source.indexOf('_ttsHighlightRects = rects');
      expect(goToIndex, greaterThan(0));
      expect(highlightIndex, greaterThan(goToIndex));
    });

    test('EPUB orchestrates JS page turns through snapshot host, RTL and '
        'double-page fallback', () {
      final source =
          File('lib/screens/readingScreens/epubReader.dart').readAsStringSync();
      expect(source, contains('PageTurnHost('));
      expect(source, contains('takeScreenshot()'));
      expect(source, contains("handlerName: 'onPageTurn'"));
      expect(source, contains('_turnEpubPage('));
      expect(source, contains('effectivePageTransitionMode('));
      expect(source, contains('EpubPageLayout.doublePage'));
      expect(source, contains("toUpperCase() == 'RTL'"));
      expect(source, contains('shouldReducePageMotion(context)'));
      expect(source, isNot(contains("window.JellybrisReader.next();")));
      expect(source, isNot(contains("window.JellybrisReader.prev();")));
      final js = File('assets/epub_reader/reader.js').readAsStringSync();
      expect(js, contains('function nextRaw()'));
      expect(js, contains('function prevRaw()'));
      expect(js, contains("call('onPageTurn', { forward: true })"));
      expect(js, contains("call('onPageTurn', { forward: false })"));
      expect(js, contains('nextRaw: nextRaw'));
      expect(js, contains('makeTtsHighlightVisible'));
      // TTS internal navigation still calls rendition.next/prev directly.
      expect(js, contains('await rendition.next();'));
    });

    test('settings expose Disabled / Slide / 3D page turn choices', () {
      final source =
          File('lib/screens/MainScreens/settingsScreen.dart').readAsStringSync();
      expect(source, contains('pageTransitionDropdown'));
      expect(source, contains('pageTransitionModeValue('));
      expect(source, contains('savePageTransitionMode('));
      expect(source, contains('pageTransitionTurn'));
      expect(source, contains('pageTransitionSlide'));
      expect(source, contains('pageTransitionDisabled'));
    });
  });
}
