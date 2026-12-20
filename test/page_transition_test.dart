import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/page_transition.dart';
import 'package:jellybris/widgets/page_turn_transition.dart';
import 'package:shared_preferences/shared_preferences.dart';

ui.Image _testImage() {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 8, 8),
    Paint()..color = const Color(0xFF336699),
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(8, 8);
  picture.dispose();
  return image;
}

class _Harness extends StatefulWidget {
  final PageTransitionMode mode;
  final bool rtl;
  final bool reduceMotion;
  final Future<PageSnapshot?> Function() capture;

  const _Harness({
    required this.mode,
    required this.capture,
    this.rtl = false,
    this.reduceMotion = false,
  });

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  final PageTurnHostController controller = PageTurnHostController();
  int page = 1;
  bool committed = false;
  bool? played;

  Future<void> _turn() async {
    final target = page + 1;
    final result = await controller.play(
      mode: widget.mode,
      forward: true,
      rtl: widget.rtl,
      reduceMotion: widget.reduceMotion,
      onPageSwitched: () async {
        if (mounted) setState(() => page = target);
      },
      onCommitted: () {
        if (mounted) setState(() => committed = true);
      },
      captureOverride: widget.capture,
    );
    if (mounted) {
      setState(() {
        played = result;
        if (!result) page = target;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Text('page $page'),
          Text('committed $committed'),
          Text('played $played'),
          TextButton(
            key: const Key('turnPage'),
            onPressed: _turn,
            child: const Text('turn'),
          ),
          Expanded(
            child: PageTurnHost(
              controller: controller,
              captureOverride: widget.capture,
              child: Center(child: Text('content $page')),
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  group('Page transition preferences', () {
    test('parses, serializes and persists the selected mode', () async {
      expect(parsePageTransitionMode(null), PageTransitionMode.pageTurn);
      expect(parsePageTransitionMode('disabled'),
          PageTransitionMode.disabled);
      expect(parsePageTransitionMode('none'), PageTransitionMode.disabled);
      expect(parsePageTransitionMode('slide'), PageTransitionMode.slide);
      expect(parsePageTransitionMode('turn'), PageTransitionMode.pageTurn);
      expect(parsePageTransitionMode('pageTurn'), PageTransitionMode.pageTurn);
      expect(pageTransitionModeValue(PageTransitionMode.disabled), 'disabled');
      expect(pageTransitionModeValue(PageTransitionMode.slide), 'slide');
      expect(pageTransitionModeValue(PageTransitionMode.pageTurn), 'turn');

      SharedPreferences.setMockInitialValues({
        pageTransitionPreference: 'slide',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(await loadPageTransitionMode(prefs), PageTransitionMode.slide);
      await savePageTransitionMode(prefs, PageTransitionMode.pageTurn);
      expect(prefs.getString(pageTransitionPreference), 'turn');
    });

    test('uses short durations for TTS-driven page changes', () {
      expect(pageTransitionDuration(PageTransitionMode.disabled),
          Duration.zero);
      expect(pageTransitionDuration(PageTransitionMode.slide),
          const Duration(milliseconds: 200));
      expect(pageTransitionDuration(PageTransitionMode.slide, fast: true),
          const Duration(milliseconds: 110));
      expect(pageTransitionDuration(PageTransitionMode.pageTurn),
          const Duration(milliseconds: 220));
      expect(pageTransitionDuration(PageTransitionMode.pageTurn, fast: true),
          const Duration(milliseconds: 120));
    });

    test('double-page spreads fall back from 3D turn to slide', () {
      expect(
        effectivePageTransitionMode(PageTransitionMode.pageTurn,
            doublePage: true),
        PageTransitionMode.slide,
      );
      expect(
        effectivePageTransitionMode(PageTransitionMode.pageTurn,
            doublePage: false),
        PageTransitionMode.pageTurn,
      );
      expect(
        effectivePageTransitionMode(PageTransitionMode.disabled,
            doublePage: true),
        PageTransitionMode.disabled,
      );
    });
  });

  group('PageTurnTransition rendering', () {
    testWidgets('renders 3D and slide overlays without exceptions', (
      tester,
    ) async {
      final image = _testImage();
      addTearDown(image.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: PageTurnTransition(
              snapshot: PageSnapshot(image: image),
              animation: const AlwaysStoppedAnimation(0.5),
              mode: PageTransitionMode.pageTurn,
              forward: true,
              rtl: false,
            ),
          ),
        ),
      ));
      expect(find.byKey(const Key('pageTurnOverlay')), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: PageTurnTransition(
              snapshot: PageSnapshot(image: image),
              animation: const AlwaysStoppedAnimation(0.25),
              mode: PageTransitionMode.slide,
              forward: true,
              rtl: true,
            ),
          ),
        ),
      ));
      expect(find.byKey(const Key('pageTurnOverlay')), findsOneWidget);
      expect(find.byType(Transform), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('PageTurnHost', () {
    testWidgets('animates outgoing page, switches underneath and commits last',
        (tester) async {
      var captures = 0;
      await tester.pumpWidget(MaterialApp(
        home: _Harness(
          mode: PageTransitionMode.pageTurn,
          capture: () async {
            captures++;
            return PageSnapshot(image: _testImage());
          },
        ),
      ));
      expect(find.text('page 1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('turnPage')));
      await tester.pump();
      await tester.pump();
      expect(captures, 1);
      expect(find.byKey(const Key('pageTurnOverlay')), findsOneWidget);
      // Destination page is already mounted underneath the outgoing snapshot.
      expect(find.text('content 2'), findsOneWidget);
      expect(find.text('content 1'), findsNothing);
      expect(find.text('committed false'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('pageTurnOverlay')), findsOneWidget);
      expect(find.text('committed false'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump();
      expect(find.byKey(const Key('pageTurnOverlay')), findsNothing);
      expect(find.text('committed true'), findsOneWidget);
      expect(find.text('played true'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('slide mode also commits only after animation completes',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: _Harness(
          mode: PageTransitionMode.slide,
          rtl: true,
          capture: () async => PageSnapshot(image: _testImage()),
        ),
      ));
      await tester.tap(find.byKey(const Key('turnPage')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('pageTurnOverlay')), findsOneWidget);
      expect(find.text('committed false'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(find.byKey(const Key('pageTurnOverlay')), findsNothing);
      expect(find.text('committed true'), findsOneWidget);
    });

    testWidgets('disabled mode skips capture and switches immediately', (
      tester,
    ) async {
      var captures = 0;
      await tester.pumpWidget(MaterialApp(
        home: _Harness(
          mode: PageTransitionMode.disabled,
          capture: () async {
            captures++;
            return PageSnapshot(image: _testImage());
          },
        ),
      ));
      await tester.tap(find.byKey(const Key('turnPage')));
      await tester.pump();
      await tester.pump();
      expect(captures, 0);
      expect(find.byKey(const Key('pageTurnOverlay')), findsNothing);
      expect(find.text('page 2'), findsOneWidget);
      expect(find.text('played false'), findsOneWidget);
    });

    testWidgets('reduced motion (MediaQuery.disableAnimations) skips animation',
        (tester) async {
      var captures = 0;
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _Harness(
            mode: PageTransitionMode.pageTurn,
            capture: () async {
              captures++;
              return PageSnapshot(image: _testImage());
            },
          ),
        ),
      ));
      await tester.tap(find.byKey(const Key('turnPage')));
      await tester.pump();
      await tester.pump();
      expect(captures, 0);
      expect(find.byKey(const Key('pageTurnOverlay')), findsNothing);
      expect(find.text('page 2'), findsOneWidget);
      expect(find.text('played false'), findsOneWidget);
    });

    testWidgets('capture failure falls back without animation', (
      tester,
    ) async {
      await tester.pumpWidget(MaterialApp(
        home: _Harness(
          mode: PageTransitionMode.pageTurn,
          capture: () async => null,
        ),
      ));
      await tester.tap(find.byKey(const Key('turnPage')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('pageTurnOverlay')), findsNothing);
      expect(find.text('page 2'), findsOneWidget);
      expect(find.text('played false'), findsOneWidget);
      expect(find.text('committed false'), findsOneWidget);
    });
  });
}
