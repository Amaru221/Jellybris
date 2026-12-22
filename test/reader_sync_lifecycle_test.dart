import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/reader_sync_lifecycle.dart';
import 'package:jellybris/services/reading_session_tracker.dart';
import 'package:jellybris/services/reading_sync_controller.dart';

class _FakeAnnotationController extends AnnotationSyncController {
  int _generation = 0;
  final List<String> opened = [];
  final List<String> localChanges = [];

  @override
  int get syncGeneration => _generation;

  void bumpGeneration() {
    _generation++;
    notifyListeners();
  }

  @override
  Future<void> onBookOpened({required String itemId}) async {
    opened.add(itemId);
    _generation++;
  }

  @override
  Future<void> onLocalChange({required String itemId}) async {
    localChanges.add(itemId);
  }
}

class _FakeSessionTracker extends ReadingSessionTracker {
  int starts = 0;
  int ends = 0;
  String? lastItemId;

  @override
  Future<void> startSession({required String itemId}) async {
    starts++;
    lastItemId = itemId;
  }

  @override
  Future<void> endSession() async {
    ends++;
  }
}

class _FakeReadingController extends ReadingSyncController {
  final List<Map<String, Object?>> progressCalls = [];

  @override
  Future<void> onProgressChanged({
    required String itemId,
    required double percentage,
    String position = '',
    bool isFinished = false,
    int currentPage = 0,
    int totalPages = 0,
    int chapterIndex = 0,
    String chapterTitle = '',
    int pageInChapter = 0,
    int totalPagesInChapter = 0,
    bool preserveMetadata = false,
    bool trackAchievements = true,
  }) async {
    progressCalls.add({
      'itemId': itemId,
      'percentage': percentage,
      'currentPage': currentPage,
      'totalPages': totalPages,
    });
  }
}

void main() {
  test('lifecycle coordinates annotation reload, session and progress sync',
      () async {
    final annotation = _FakeAnnotationController();
    final tracker = _FakeSessionTracker();
    final reading = _FakeReadingController();
    var reloads = 0;
    final lifecycle = ReaderSyncLifecycle(
      itemId: 'book-1',
      onAnnotationsReloaded: () async => reloads++,
      annotationController: annotation,
      sessionTracker: tracker,
      readingController: reading,
    );

    lifecycle.start();
    expect(tracker.starts, 1);
    expect(tracker.lastItemId, 'book-1');

    annotation.bumpGeneration();
    await Future<void>.delayed(Duration.zero);
    expect(reloads, 1);

    // Same generation does not trigger another reload.
    annotation.notifyListeners();
    await Future<void>.delayed(Duration.zero);
    expect(reloads, 1);

    lifecycle.notifyLocalChange();
    await Future<void>.delayed(Duration.zero);
    expect(annotation.localChanges, ['book-1']);

    await lifecycle.notifyProgressChanged(
      itemId: 'book-1',
      percentage: 42.5,
      currentPage: 3,
      totalPages: 10,
    );
    expect(reading.progressCalls.single['percentage'], 42.5);
    expect(reading.progressCalls.single['currentPage'], 3);

    lifecycle.dispose();
    expect(tracker.ends, 1);
    annotation.bumpGeneration();
    await Future<void>.delayed(Duration.zero);
    expect(reloads, 1);

    // Disposing twice is safe and does not end another session.
    lifecycle.dispose();
    expect(tracker.ends, 1);
  });

  test('lifecycle can skip starting a session (Linux EPUB fallback)', () {
    final tracker = _FakeSessionTracker();
    final lifecycle = ReaderSyncLifecycle(
      itemId: 'book-linux',
      onAnnotationsReloaded: () async {},
      annotationController: _FakeAnnotationController(),
      sessionTracker: tracker,
      readingController: _FakeReadingController(),
    );
    lifecycle.start(startSession: false);
    expect(tracker.starts, 0);
    lifecycle.dispose();
    expect(tracker.ends, 0);
  });

  testWidgets('syncOnOpen opens the book and updates the sync generation',
      (tester) async {
    final annotation = _FakeAnnotationController();
    final lifecycle = ReaderSyncLifecycle(
      itemId: 'book-open',
      onAnnotationsReloaded: () async {},
      annotationController: annotation,
      sessionTracker: _FakeSessionTracker(),
      readingController: _FakeReadingController(),
    );
    late BuildContext capturedContext;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        capturedContext = context;
        return const SizedBox.shrink();
      }),
    ));
    await lifecycle.syncOnOpen(capturedContext);
    expect(annotation.opened, ['book-open']);
    expect(annotation.syncGeneration, 1);
  });
}
