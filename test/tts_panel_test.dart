import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/tts_service.dart';
import 'package:jellybris/widgets/tts_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tts_service_test.dart' show FakeTtsEngine;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('TtsPanel selects a chapter and controls playback', (
    tester,
  ) async {
    final engine = FakeTtsEngine();
    final controller = TtsController(engine: engine, pauseWaiter: (_) async {});
    await controller.initialize();
    addTearDown(controller.dispose);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TtsPanel(
          controller: controller,
          segments: [
            TtsSegment(
              title: 'Capítulo 1',
              loadText: () async => 'Texto del primer capítulo.',
            ),
            TtsSegment(
              title: 'Capítulo 2',
              loadText: () async => 'Texto del segundo capítulo.',
            ),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ttsPanel')), findsOneWidget);
    expect(find.byKey(const Key('ttsChapterSelector')), findsOneWidget);
    expect(find.text('Listo para leer'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ttsStartButton')));
    await tester.pumpAndSettle();
    expect(engine.spoken.last, 'Texto del primer capítulo');
    expect(find.textContaining('Reproduciendo 1/1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ttsPlayPauseButton')));
    await tester.pumpAndSettle();
    expect(engine.paused, true);
    expect(find.text('En pausa'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ttsPlayPauseButton')));
    await tester.pumpAndSettle();
    expect(engine.spoken.length, 2);

    await tester.tap(find.byKey(const Key('ttsStopButton')));
    await tester.pumpAndSettle();
    expect(find.text('Listo para leer'), findsOneWidget);

    // Select chapter 2 and play it.
    await tester.tap(find.byKey(const Key('ttsChapterSelector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Capítulo 2').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ttsStartButton')));
    await tester.pumpAndSettle();
    expect(engine.spoken.last, 'Texto del segundo capítulo');
  });

  testWidgets('TtsPanel shows a clear message when TTS is unavailable', (
    tester,
  ) async {
    final controller = TtsController(engine: UnsupportedTtsEngine(), pauseWaiter: (_) async {});
    await controller.initialize();
    addTearDown(controller.dispose);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TtsPanel(controller: controller, segments: const []),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Lectura en voz alta no disponible'), findsOneWidget);
    expect(find.textContaining('seguir leyendo'), findsOneWidget);
  });

  testWidgets('TtsMiniBar appears only while active and controls playback', (
    tester,
  ) async {
    final engine = FakeTtsEngine();
    final controller = TtsController(engine: engine, pauseWaiter: (_) async {});
    await controller.initialize();
    addTearDown(controller.dispose);
    var opened = false;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TtsMiniBar(
          controller: controller,
          onOpenPanel: () => opened = true,
        ),
      ),
    ));
    expect(find.byKey(const Key('ttsMiniBar')), findsNothing);

    await controller.speakText('«Hola, mundo!»', title: 'Libro');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ttsMiniBar')), findsOneWidget);
    expect(find.textContaining('Libro'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ttsMiniPlayPause')));
    await tester.pumpAndSettle();
    expect(engine.paused, true);

    await tester.tap(find.byKey(const Key('ttsMiniStop')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ttsMiniBar')), findsNothing);

    await controller.speakText('Otra vez…', title: 'Libro');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ttsMiniBar')));
    expect(opened, true);
  });
}
