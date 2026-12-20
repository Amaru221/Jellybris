import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/epub_font_options.dart';
import 'package:jellybris/widgets/epub_font_menu_button.dart';

void main() {
  group('EPUB font options', () {
    test('includes book default and user-selectable families', () {
      expect(epubFontOptions.first.id, epubDefaultFontId);
      expect(epubFontOptions.first.isBookDefault, isTrue);
      expect(epubFontOptions.first.cssStack, isNull);
      expect(epubFontOptions.length, greaterThanOrEqualTo(5));
      expect(epubFontOptions.map((option) => option.id).toSet().length,
          epubFontOptions.length);
      expect(epubFontOptionById('georgia').label, 'Georgia');
      expect(epubFontOptionById('courier').genericFamily, 'monospace');
      expect(epubFontOptionById('does-not-exist').id, epubDefaultFontId);
    });

    test('builds CSS stacks and Flutter fallback families', () {
      final georgia = epubFontOptionById('georgia');
      expect(georgia.isBookDefault, isFalse);
      expect(georgia.previewFamily, 'Georgia');
      expect(georgia.fallbackFamilies,
          ['Times New Roman', 'Liberation Serif', 'DejaVu Serif']);
      expect(
        georgia.cssStack,
        '"Georgia", "Times New Roman", "Liberation Serif", "DejaVu Serif", serif',
      );
      expect(epubFontOptionById(epubDefaultFontId).fallbackFamilies, isEmpty);
    });
  });

  group('EPUB reader font support', () {
    test('reader script applies and restores the default book font', () {
      final readerJs = File('assets/epub_reader/reader.js').readAsStringSync();
      expect(readerJs, contains('function applyUserFontToDocument(doc)'));
      expect(readerJs, contains("style[data-jellybris=\"font\"]"));
      expect(readerJs,
          contains("'html, body, body *:not(code):not(pre):not(kbd):not(samp) { font-family: ' +"));
      expect(readerJs, contains('fontStack = stack ? String(stack) : \'\';'));
      expect(readerJs, contains('setFontFamily: setFontFamily'));
      expect(readerJs,
          contains("fontStack = payload.fontFamily ? String(payload.fontFamily) : '';"));
    });

    testWidgets('font menu lists options and reports the selected font',
        (tester) async {
      EpubFontOption? selected;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            actions: [
              EpubFontMenuButton(
                selected: epubFontOptionById(epubDefaultFontId),
                onSelected: (option) => selected = option,
              ),
            ],
          ),
        ),
      ));
      await tester.tap(find.byKey(const Key('epubFontMenuButton')));
      await tester.pumpAndSettle();
      expect(find.text('Fuente del libro'), findsOneWidget);
      expect(find.text('Georgia'), findsOneWidget);
      expect(find.byKey(const Key('epubFontOption-courier')), findsOneWidget);

      await tester.tap(find.byKey(const Key('epubFontOption-courier')));
      await tester.pumpAndSettle();
      expect(selected?.id, 'courier');
    });
  });
}
