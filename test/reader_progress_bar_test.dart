import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/reading_progress.dart';
import 'package:jellybris/widgets/reader_progress_bar.dart';

void main() {
  group('computeLegacyEpubProgress', () {
    test('combines chapter number and progress within the chapter', () {
      expect(
        computeLegacyEpubProgress(
            chapterNumber: 0, chapterProgressPercent: 0, totalChapters: 10),
        0,
      );
      expect(
        computeLegacyEpubProgress(
            chapterNumber: 1, chapterProgressPercent: 0, totalChapters: 10),
        0,
      );
      expect(
        computeLegacyEpubProgress(
            chapterNumber: 2, chapterProgressPercent: 50, totalChapters: 10),
        closeTo(0.15, 0.0001),
      );
      expect(
        computeLegacyEpubProgress(
            chapterNumber: 10, chapterProgressPercent: 100, totalChapters: 10),
        1,
      );
      expect(
        computeLegacyEpubProgress(
            chapterNumber: 5, chapterProgressPercent: 80, totalChapters: 0),
        0,
      );
    });
  });

  group('ReaderProgressBar', () {
    for (final width in [360.0, 1280.0, 1920.0]) {
      testWidgets('spans the full navbar width at ${width.toInt()} px',
          (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              title: const Text('Reader'),
              bottom: const ReaderProgressBar(value: 0.42),
            ),
          ),
        ));
        await tester.pump();

        expect(tester.takeException(), isNull);
        final bar = find.byKey(const Key('readerProgressBar'));
        expect(bar, findsOneWidget);
        final size = tester.getSize(find.byType(ReaderProgressBar));
        expect(size.width, width);
        expect(size.height, 3);
        final indicator = tester.widget<LinearProgressIndicator>(bar);
        expect(indicator.value, closeTo(0.42, 0.0001));
        expect(tester.getSize(bar).width, width);
      });
    }

    testWidgets('clamps progress values and exposes preferred size',
        (tester) async {
      const tooHigh = ReaderProgressBar(value: 2.5);
      const tooLow = ReaderProgressBar(value: -1);
      const taller = ReaderProgressBar(value: 0.5, height: 6);
      expect(tooHigh.preferredSize, const Size.fromHeight(3));
      expect(taller.preferredSize, const Size.fromHeight(6));

      Future<double?> indicatorValue(double value) async {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              bottom: ReaderProgressBar(value: value),
            ),
          ),
        ));
        final indicator = tester.widget<LinearProgressIndicator>(
            find.byKey(const Key('readerProgressBar')));
        return indicator.value;
      }

      expect(await indicatorValue(2.5), 1.0);
      expect(await indicatorValue(-1), 0.0);
      expect(await indicatorValue(double.nan), 0.0);
      expect(tooLow.value, -1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows a horizontally sweeping loader while loading',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            bottom: const ReaderProgressBar(value: 0.25, loading: true),
          ),
        ),
      ));
      await tester.pump();
      expect(find.byKey(const Key('readerProgressBar')), findsOneWidget);
      final sweep = find.byKey(const Key('readerProgressBarSweep'));
      expect(sweep, findsOneWidget);
      final first = tester.getTopLeft(sweep).dx;
      await tester.pump(const Duration(milliseconds: 300));
      final second = tester.getTopLeft(sweep).dx;
      expect(second, greaterThan(first));
      await tester.pump(const Duration(milliseconds: 300));
      final third = tester.getTopLeft(sweep).dx;
      expect(third, greaterThan(second));
      expect(tester.takeException(), isNull);
    });

    testWidgets('switches from sweeping loader back to determinate progress',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            bottom: const ReaderProgressBar(value: 0.5, loading: true),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('readerProgressBarSweep')), findsOneWidget);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            bottom: const ReaderProgressBar(value: 0.5, loading: false),
          ),
        ),
      ));
      await tester.pump();
      expect(find.byKey(const Key('readerProgressBarSweep')), findsNothing);
      final indicator = tester.widget<LinearProgressIndicator>(
          find.byKey(const Key('readerProgressBar')));
      expect(indicator.value, 0.5);
      expect(tester.takeException(), isNull);
    });
  });
}
