import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/epub_font_options.dart';
import 'package:jellybris/utils/epub_page_layout.dart';
import 'package:jellybris/widgets/epub_font_menu_button.dart';

void main() {
  group('EPUB compact layout helpers', () {
    test('uses bottom navigation on mobile and narrow desktop windows', () {
      expect(useEpubBottomNavigation(isDesktop: false, width: 1280), isTrue);
      expect(useEpubBottomNavigation(isDesktop: true, width: 719), isTrue);
      expect(useEpubBottomNavigation(isDesktop: true, width: 720), isFalse);
      expect(useEpubBottomNavigation(isDesktop: true, width: 1280), isFalse);
      expect(epubCompactLayoutBreakpoint, 720);
    });

    test('font scale is clamped and stepped by 10 percent', () {
      expect(clampEpubFontScale(20), epubMinFontScale);
      expect(clampEpubFontScale(999), epubMaxFontScale);
      expect(clampEpubFontScale(110), 110);
      expect(nextEpubFontScale(100, epubFontScaleStep), 110);
      expect(nextEpubFontScale(100, -epubFontScaleStep), 90);
      expect(nextEpubFontScale(epubMaxFontScale, epubFontScaleStep),
          epubMaxFontScale);
      expect(nextEpubFontScale(epubMinFontScale, -epubFontScaleStep),
          epubMinFontScale);
    });
  });

  group('EPUB reader mobile navbar and font scale', () {
    test('reader uses compact top bar and bottom navbar on narrow layouts', () {
      final source = File('lib/screens/readingScreens/epubReader.dart')
          .readAsStringSync();
      expect(source, contains('useEpubBottomNavigation('));
      expect(source, contains('bottomNavigationBar:'));
      expect(source, contains("Key('epubPreviousPageButton')"));
      expect(source, contains("Key('epubNextPageButton')"));
      expect(source, contains("Key('epubFontDecreaseButton')"));
      expect(source, contains("Key('epubFontIncreaseButton')"));
      expect(source, contains('_buildMobileBottomBar(context)'));
    });

    test('reader script applies font scale in the content iframe', () {
      final readerJs = File('assets/epub_reader/reader.js').readAsStringSync();
      expect(readerJs, contains('function applyFontScaleToDocument(doc)'));
      expect(readerJs, contains("style[data-jellybris=\"size\"]"));
      expect(readerJs, contains('function setFontScale(scale)'));
      expect(readerJs, contains('setFontScale: setFontScale'));
      expect(readerJs, contains('payload.fontScale'));
      expect(readerJs,
          contains("'html { font-size: ' + fontScale + '% !important; }'"));
    });

    testWidgets('font menu fits and opens at 360 px in compact mode',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      EpubFontOption? selected;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          bottomNavigationBar: SizedBox(
            height: 52,
            child: Row(
              children: [
                Expanded(
                  child: Center(
                    child: EpubFontMenuButton(
                      compact: true,
                      selected: epubFontOptionById(epubDefaultFontId),
                      onSelected: (option) => selected = option,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ));
      await tester.tap(find.byKey(const Key('epubFontMenuButton')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('epubFontOption-georgia')), findsOneWidget);
      final georgia = find.byKey(const Key('epubFontOption-georgia'));
      await tester.ensureVisible(georgia);
      await tester.tap(georgia);
      await tester.pumpAndSettle();
      expect(selected?.id, 'georgia');
    });
  });
}
