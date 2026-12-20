import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/epub_reader_colors.dart';
import 'package:jellybris/widgets/epub_reading_colors_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EpubReaderColors model', () {
    test('follows app theme by default and resolves light/dark defaults', () {
      const colors = EpubReaderColors.followApp();
      expect(colors.followsApp, isTrue);
      expect(colors.isCustom, isFalse);
      expect(colors.effectiveBackground(false), 0xFFFFFFFF);
      expect(colors.effectiveForeground(false), 0xFF1A1A1A);
      expect(colors.effectiveBackground(true), 0xFF12141A);
      expect(colors.effectiveForeground(true), 0xFFE8E8E8);
    });

    test('custom colors are kept and luminance detects dark swatches', () {
      const colors = EpubReaderColors(
        background: 0xFFF4ECD8,
        foreground: 0xFF3B2F2F,
      );
      expect(colors.isCustom, isTrue);
      expect(colors.followsApp, isFalse);
      expect(colors.effectiveBackground(true), 0xFFF4ECD8);
      expect(colors.effectiveForeground(false), 0xFF3B2F2F);
      expect(isDarkEpubColor(0xFFF4ECD8), isFalse);
      expect(isDarkEpubColor(0xFF000000), isTrue);
      expect(isDarkEpubColor(0xFFFFFFFF), isFalse);
    });

    test('presets and swatches are curated and include preset colors', () {
      expect(epubColorPresets.length, greaterThanOrEqualTo(8));
      expect(epubColorPresets.map((p) => p.id).toSet().length,
          epubColorPresets.length);
      final backgrounds =
          epubBackgroundSwatches.map((s) => s.color).toSet();
      final foregrounds = epubTextSwatches.map((s) => s.color).toSet();
      for (final preset in epubColorPresets) {
        expect(backgrounds, contains(preset.background));
        expect(foregrounds, contains(preset.foreground));
        expect(isDarkEpubColor(preset.background),
            isNot(isDarkEpubColor(preset.foreground)));
      }
    });

    test('persists custom colors and clears them for the app theme', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(loadEpubReaderColors(prefs).followsApp, isTrue);

      const custom = EpubReaderColors(
        background: 0xFFF4ECD8,
        foreground: 0xFF3B2F2F,
      );
      await saveEpubReaderColors(prefs, custom);
      final loaded = loadEpubReaderColors(prefs);
      expect(loaded.isCustom, isTrue);
      expect(loaded.background, custom.background);
      expect(loaded.foreground, custom.foreground);

      await saveEpubReaderColors(prefs, const EpubReaderColors.followApp());
      expect(loadEpubReaderColors(prefs).followsApp, isTrue);
      expect(prefs.getInt(epubReaderBackgroundPreference), isNull);
      expect(prefs.getInt(epubReaderForegroundPreference), isNull);
    });
  });

  group('EpubReaderColors dialog', () {
    Future<void> setViewSize(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    }

    testWidgets('selects a preset and applies it', (tester) async {
      await setViewSize(tester, const Size(1280, 800));
      EpubReaderColors? result;
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: EpubColorsButton(
            current: const EpubReaderColors.followApp(),
            onSelected: (colors) => result = colors,
          ),
        ),
      ));

      await tester.tap(find.byKey(const Key('epubColorsButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('epubColorsDialog')), findsOneWidget);
      expect(find.text('Colores de lectura'), findsOneWidget);
      expect(find.byKey(const Key('epubReaderColorsPreview')), findsOneWidget);

      await tester.tap(find.byKey(const Key('epubColorPreset-sepia')));
      await tester.pumpAndSettle();
      final preview = tester.widget<Container>(
          find.byKey(const Key('epubReaderColorsPreview')));
      final decoration = preview.decoration as BoxDecoration;
      expect(decoration.color, const Color(0xFFF4ECD8));

      await tester.tap(find.byKey(const Key('epubColorsApply')));
      await tester.pumpAndSettle();
      expect(result?.background, 0xFFF4ECD8);
      expect(result?.foreground, 0xFF3B2F2F);
    });

    testWidgets('combines background and text swatches independently',
        (tester) async {
      await setViewSize(tester, const Size(360, 800));
      EpubReaderColors? result;
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: EpubColorsButton(
            current: const EpubReaderColors.followApp(),
            onSelected: (colors) => result = colors,
          ),
        ),
      ));
      await tester.tap(find.byKey(const Key('epubColorsButton')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final bgKey = find.byKey(const Key('epubBgColor-${0xFFFAF3E0}'));
      await tester.ensureVisible(bgKey);
      await tester.pumpAndSettle();
      await tester.tap(bgKey);
      await tester.pumpAndSettle();
      final fgKey = find.byKey(const Key('epubFgColor-${0xFF4A3828}'));
      await tester.ensureVisible(fgKey);
      await tester.pumpAndSettle();
      await tester.tap(fgKey);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('epubColorsApply')));
      await tester.pumpAndSettle();
      expect(result?.background, 0xFFFAF3E0);
      expect(result?.foreground, 0xFF4A3828);
    });

    testWidgets('app theme preset restores follow-app behavior',
        (tester) async {
      await setViewSize(tester, const Size(1280, 800));
      EpubReaderColors? result;
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: EpubColorsButton(
            current: const EpubReaderColors(
              background: 0xFF1C1F24,
              foreground: 0xFFD8DEE9,
            ),
            onSelected: (colors) => result = colors,
          ),
        ),
      ));
      await tester.tap(find.byKey(const Key('epubColorsButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('epubColorPreset-app')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('epubColorsApply')));
      await tester.pumpAndSettle();
      expect(result?.followsApp, isTrue);
    });
  });

  group('EPUB reader color script', () {
    test('applies and removes custom colors in Epub.js contents', () {
      final readerJs = File('assets/epub_reader/reader.js').readAsStringSync();
      expect(readerJs, contains('function applyReadingColorsToDocument(doc)'));
      expect(readerJs, contains("style[data-jellybris=\"colors\"]"));
      expect(readerJs, contains('function setReadingColors(background, textColor)'));
      expect(readerJs, contains('setReadingColors: setReadingColors'));
      expect(readerJs, contains('payload.backgroundColor'));
      expect(readerJs, contains('payload.textColor'));
      expect(readerJs, contains("'html, body { background-color: '"));
      expect(readerJs, contains("'html body *:not(code):not(pre):not(kbd):not(samp) { color: '"));
      expect(readerJs, contains('--jb-reader-background'));
      expect(readerJs, contains('effectiveReadingBackground()'));
      expect(readerJs, contains("rendition.themes.override('background'"));
      final readerCss = File('assets/epub_reader/reader.css').readAsStringSync();
      expect(readerCss, contains('--jb-reader-background'));
      expect(readerCss, contains('#viewer iframe'));
    });
  });
}
