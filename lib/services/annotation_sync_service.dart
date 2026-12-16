// Sync triggers, retry/backoff and connectivity recovery for annotations
// (Etapa 4 / E4-T8).

import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/annotation_sync_engine.dart';

typedef AnnotationSyncDelay = Future<void> Function(Duration duration);

bool hasOnlineConnectivity(List<ConnectivityResult> results) =>
    results.any((result) => result != ConnectivityResult.none);

Stream<bool> onlineConnectivityStream([Connectivity? connectivity]) =>
    (connectivity ?? Connectivity())
        .onConnectivityChanged
        .map(hasOnlineConnectivity);

class AnnotationSyncService {
  AnnotationSyncService({
    required this.engine,
    this.maxAttempts = 3,
    this.initialBackoff = const Duration(seconds: 1),
    this.backoffMultiplier = 2.0,
    AnnotationSyncDelay? delay,
  }) : _delay = delay ?? ((duration) => Future<void>.delayed(duration));

  final AnnotationSynchronizer engine;
  final int maxAttempts;
  final Duration initialBackoff;
  final double backoffMultiplier;
  final AnnotationSyncDelay _delay;

  /// Sync to run when the user signs in (all annotations of [userId]).
  Future<AnnotationSyncSummary> syncOnLogin({
    required String userId,
    CancelToken? cancelToken,
  }) =>
      syncWithRetry(userId: userId, cancelToken: cancelToken);

  /// Sync to run when a book is opened (scoped incremental sync + pending).
  Future<AnnotationSyncSummary> syncOnBookOpened({
    required String userId,
    required String itemId,
    CancelToken? cancelToken,
  }) =>
      syncWithRetry(
        userId: userId,
        itemId: itemId,
        cancelToken: cancelToken,
      );

  /// Runs [AnnotationSyncEngine.sync] with exponential backoff for transient
  /// network/server errors. Non-retryable errors propagate immediately.
  Future<AnnotationSyncSummary> syncWithRetry({
    required String userId,
    String? itemId,
    CancelToken? cancelToken,
  }) async {
    var attempt = 0;
    while (true) {
      try {
        return await engine.sync(
          userId: userId,
          itemId: itemId,
          cancelToken: cancelToken,
        );
      } on AnnotationApiException catch (error) {
        final canRetry = _isRetryable(error) && attempt + 1 < maxAttempts;
        if (!canRetry) rethrow;
        final wait = initialBackoff * math.pow(backoffMultiplier, attempt);
        await _delay(wait);
        attempt++;
      }
    }
  }

  /// Listens to an online/offline stream and triggers a retried sync whenever
  /// connectivity transitions from offline to online.
  StreamSubscription<bool> startConnectivityRecovery({
    required Stream<bool> onlineStream,
    required String Function() userIdProvider,
    String? itemId,
    Future<void> Function(AnnotationSyncSummary summary)? onSynced,
    void Function(Object error, StackTrace stack)? onError,
  }) {
    bool? wasOnline;
    return onlineStream.listen((online) {
      final previous = wasOnline;
      wasOnline = online;
      if (!online || previous != false) return;
      unawaited(() async {
        try {
          final summary =
              await syncWithRetry(userId: userIdProvider(), itemId: itemId);
          await onSynced?.call(summary);
        } on Object catch (error, stack) {
          onError?.call(error, stack);
        }
      }());
    });
  }

  static bool _isRetryable(AnnotationApiException error) =>
      error.kind == AnnotationApiErrorKind.networkError ||
      error.kind == AnnotationApiErrorKind.serverError;
}
