import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/AudioPicker.dart';
import 'package:jellybris/screens/EditScreen.dart';
import 'package:jellybris/screens/offlineBookReader.dart';

Entry _entry() {
  return Entry(
    id: 'book-1',
    title: 'La bailarina cuántica',
    description: 'Una novela de prueba con **markdown**.',
    imagePath: '',
    releaseDate: '2024-05-10',
    path: 'book.epub',
    url: 'http://127.0.0.1:8096',
    tags: const ['fantasía', 'clásico'],
    rating: 8,
    type: EntryType.book,
  );
}

Widget _localized(Widget child) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('es'),
    home: child,
  );
}

void _setViewSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('E3-T3 EditScreen responsive', () {
    for (final width in [360.0, 768.0, 1280.0, 1920.0]) {
      testWidgets('renders edit and preview without overflow at ${width.toInt()} px',
          (tester) async {
        _setViewSize(tester, Size(width, 800));

        await tester.pumpWidget(_localized(EditScreen(entry: _entry())));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('editTitleField')), findsOneWidget);
        expect(find.byKey(const Key('editSaveDeviceButton')), findsOneWidget);

        await tester.tap(find.byIcon(Icons.visibility));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('La bailarina cuántica'), findsOneWidget);
        expect(find.text('Descripción: '), findsOneWidget);
      });
    }

    testWidgets('uses an adaptive date dialog instead of a bottom sheet',
        (tester) async {
      _setViewSize(tester, const Size(360, 800));

      await tester.pumpWidget(_localized(EditScreen(entry: _entry())));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('editReleaseDateButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('editReleaseDateDialog')), findsOneWidget);
      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('editReleaseDateDialog')), findsNothing);
    });

    testWidgets('accepting the date dialog updates the release date',
        (tester) async {
      _setViewSize(tester, const Size(1280, 800));

      await tester.pumpWidget(_localized(EditScreen(entry: _entry())));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('editReleaseDateButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('editReleaseDateDialog')), findsOneWidget);

      await tester.tap(find.text('ACEPTAR'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('editReleaseDateDialog')), findsNothing);
      expect(find.text('2024-05-10'), findsOneWidget);
    });
  });

  group('E3-T3 AudioPicker adaptive', () {
    for (final width in [360.0, 768.0, 1280.0, 1920.0]) {
      testWidgets('renders embedded picker without overflow at ${width.toInt()} px',
          (tester) async {
        _setViewSize(tester, Size(width, 800));

        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: AudioPicker(
              embedded: true,
              onClose: () {},
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('audioPickerEmbedded')), findsOneWidget);
        expect(find.byKey(const Key('audioPickerEmpty')), findsOneWidget);
      });
    }

    testWidgets('showAudioPicker uses a dialog on desktop', (tester) async {
      _setViewSize(tester, const Size(1280, 800));

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAudioPicker(context),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('audioPickerDialog')), findsOneWidget);
      expect(find.byKey(const Key('audioPickerEmpty')), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);

      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('audioPickerDialog')), findsNothing);
    });

    testWidgets('showAudioPicker uses a bottom sheet on mobile', (tester) async {
      _setViewSize(tester, const Size(360, 800));

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAudioPicker(context),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('audioPickerDialog')), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byKey(const Key('audioPickerEmbedded')), findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('audioPickerEmbedded')), findsNothing);
    });
  });

  group('E3-T3 responsive metrics and EPUB width', () {
    test('offline reader computes compact and desktop metrics', () {
      final mobile = offlineBookLayout(360);
      expect(mobile.compact, isTrue);
      expect(mobile.horizontalPadding, 12);
      expect(mobile.contentWidth, 360);
      expect(mobile.collectionCardWidth, 132);

      final tablet = offlineBookLayout(768);
      expect(tablet.compact, isFalse);
      expect(tablet.contentWidth, 768);

      final desktop = offlineBookLayout(1920);
      expect(desktop.compact, isFalse);
      expect(desktop.contentWidth, offlineBookMaxContentWidth);
      expect(desktop.gridMaxExtent, 220);
    });

    test('EPUB line width is bounded to 800 px in the Epub.js reader', () {
      final css = File('assets/epub_reader/reader.css').readAsStringSync();
      expect(css, contains('max-width: 800px'));
    });
  });
}
