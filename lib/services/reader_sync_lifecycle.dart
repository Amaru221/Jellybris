// Shared reader lifecycle for annotation sync, reading sessions and progress
// sync (E10-T11). Extracted from the EPUB, legacy EPUB, PDF and CBZ/CBR readers
// so the four implementations cannot drift apart.

import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/reading_session_tracker.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/widgets/annotation_sync_banner.dart';

class ReaderSyncLifecycle {
  ReaderSyncLifecycle({
    required this.itemId,
    required this.onAnnotationsReloaded,
    this.isActive,
    AnnotationSyncController? annotationController,
    ReadingSessionTracker? sessionTracker,
    ReadingSyncController? readingController,
  })  : _annotationController =
            annotationController ?? AnnotationSyncController.instance,
        _sessionTracker = sessionTracker ?? ReadingSessionTracker.instance,
        _readingController =
            readingController ?? ReadingSyncController.instance;

  final String itemId;
  final Future<void> Function() onAnnotationsReloaded;
  final bool Function()? isActive;
  final AnnotationSyncController _annotationController;
  final ReadingSessionTracker _sessionTracker;
  final ReadingSyncController _readingController;

  int _lastSyncGeneration = 0;
  bool _started = false;
  bool _sessionStarted = false;

  bool get _active => isActive?.call() ?? true;

  void start({bool startSession = true}) {
    if (_started) return;
    _started = true;
    _lastSyncGeneration = _annotationController.syncGeneration;
    _annotationController.addListener(_onAnnotationSyncChanged);
    if (startSession) {
      _sessionStarted = true;
      unawaited(_sessionTracker.startSession(itemId: itemId));
    }
  }

  void _onAnnotationSyncChanged() {
    if (!_active) return;
    final generation = _annotationController.syncGeneration;
    if (generation == _lastSyncGeneration) return;
    _lastSyncGeneration = generation;
    unawaited(onAnnotationsReloaded());
  }

  Future<void> syncOnOpen(BuildContext context) async {
    await _annotationController.onBookOpened(itemId: itemId);
    if (!_active) return;
    _lastSyncGeneration = _annotationController.syncGeneration;
    maybeShowAnnotationSyncSnackBar(context, _annotationController);
  }

  void notifyLocalChange() {
    unawaited(_annotationController.onLocalChange(itemId: itemId));
  }

  Future<void> notifyProgressChanged({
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
  }) {
    return _readingController.onProgressChanged(
      itemId: itemId,
      percentage: percentage,
      position: position,
      isFinished: isFinished,
      currentPage: currentPage,
      totalPages: totalPages,
      chapterIndex: chapterIndex,
      chapterTitle: chapterTitle,
      pageInChapter: pageInChapter,
      totalPagesInChapter: totalPagesInChapter,
    );
  }

  void dispose() {
    if (_started) {
      _annotationController.removeListener(_onAnnotationSyncChanged);
      _started = false;
    }
    if (_sessionStarted) {
      _sessionStarted = false;
      unawaited(_sessionTracker.endSession());
    }
  }
}
