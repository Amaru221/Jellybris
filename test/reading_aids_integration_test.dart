import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('E8 reading aids integration', () {
    test('EPUB selection menu exposes dictionary, translation and TTS actions',
        () {
      final source =
          File('lib/screens/readingScreens/epubReader.dart').readAsStringSync();
      expect(source, contains('lookupSelectionActions'));
      expect(source, contains('epubSelectionTtsButton'));
      expect(source, contains('epubSelectionLookup-'));
      expect(source, contains('showLookupDialog'));
      expect(source, contains('showTtsPanel'));
      expect(source, contains('TtsMiniBar'));
      expect(source, contains("handlerName: 'onSelectionMenu'"));
      expect(source, contains("handlerName: 'onChapterText'"));
      expect(source, contains('_chapterTextRequests'));
      expect(source, contains('requestChapterText'));
      expect(source, isNot(contains('window.JellybrisReader.getChapterText')));
      final js = File('assets/epub_reader/reader.js').readAsStringSync();
      expect(js, contains('async function requestChapterText'));
      expect(js, contains('function getCurrentChapterText'));
      expect(js, contains("call('onChapterText'"));
      expect(js, contains('requestChapterText: requestChapterText'));
      expect(js, contains('getCurrentChapterText: getCurrentChapterText'));
      expect(js, contains('async function ttsHighlightSentence'));
      expect(js, contains('function clearTtsHighlight'));
      expect(js, contains('jb-tts-highlight'));
      expect(js, contains('ttsHighlightSentence: ttsHighlightSentence'));
      expect(source, contains('_onTtsChanged'));
      expect(source, contains('ttsHighlightSentence'));
    });

    test('PDF context menu exposes dictionary, translation, TTS and panel', () {
      final source =
          File('lib/screens/readingScreens/pdfReader.dart').readAsStringSync();
      expect(source, contains("label: 'Leer en voz alta'"));
      expect(source, contains('lookupSelectionActions'));
      expect(source, contains('lookupSelectionActions)'));
      expect(source, contains('_lookupPdfSelection'));
      expect(source, contains('_speakPdfSelection'));
      expect(source, contains('pdfTtsButton'));
      expect(source, contains('showLookupDialog'));
      expect(source, contains('_updatePdfTtsHighlight'));
      expect(source, contains('_ttsHighlightRects'));
      expect(source, contains('onActivate: () => _goTo(pageNumber)'));
    });

    test('legacy EPUB menu also exposes the lookup actions', () {
      final source = File('lib/screens/readingScreens/legacyEpubReader.dart')
          .readAsStringSync();
      expect(source, contains('title: Text(context.l10n.actionDefine)'));
      expect(source, contains('title: Text(context.l10n.actionTranslate)'));
      expect(source,
          contains('title: Text(context.l10n.actionSearchWikipedia)'));
      expect(source, contains('showLookupDialog'));
    });

    test('settings expose the external services switch', () {
      final source =
          File('lib/screens/MainScreens/settingsScreen.dart').readAsStringSync();
      expect(source, contains('readingAidsCard'));
      expect(source, contains('settingsLookupExternalSwitch'));
      expect(source, contains('settingsLookupCacheSwitch'));
    });
  });
}
