// Retry/backoff and connectivity recovery for reading sync (E6-T6).

import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_sync_engine.dart';

typedef ReadingSyncDelay = Future<void> Function(Duration duration);

class ReadingSyncService {
  ReadingSyncService({
    required this.engine,
    this.maxAttempts = 3,
    this.initialBackoff = const Duration(seconds: 1),
    this.backoffMultiplier = 2.0,
    ReadingSyncDelay? delay,
  }) : _delay = delay ?? ((duration) => Future<void>.delayed(duration));

  final ReadingSyncEngine engine;
  final int maxAttempts;
  final Duration initialBackoff;
  final double backoffMultiplier;
  final ReadingSyncDelay _delay;

  Future<ReadingSyncSummary> syncOnLogin({
    required String userId,
    CancelToken? cancelToken,
  }) =>
      syncWithRetry(userId: userId, cancelToken: cancelToken);

  Future<ReadingSyncSummary> syncOnBookOpened({
    required String userId,
    required String itemId,
    CancelToken? cancelToken,
  }) =>
      syncWithRetry(userId: userId, itemId: itemId, cancelToken: cancelToken);

  Future<ReadingSyncSummary> syncWithRetry({
    required String userId,
    String? itemId,
    CancelToken? cancelToken,
  }) async {
    var attempt = 0;
    while (true) {
      try {
        return itemId == null
            ? await engine.syncPending(userId)
            : await engine.syncBook(userId: userId, itemId: itemId);
      } on AnnotationApiException catch (error) {
        final canRetry = _isRetryable(error) && attempt + 1 < maxAttempts;
        if (!canRetry) rethrow;
        final wait = initialBackoff * math.pow(backoffMultiplier, attempt);
        await _delay(wait);
        attempt++;
      }
    }
  }

  StreamSubscription<bool> startConnectivityRecovery({
    required Stream<bool> onlineStream,
    required String Function() userIdProvider,
    String? itemId,
    Future<void> Function(ReadingSyncSummary summary)? onSynced,
    void Function(Object error, StackTrace stack)? onError,
  }) {
    bool? wasOnline;
    return onlineStream.listen((online) {
      final previous = wasOnline;
      wasOnline = online;
      if (!online || previous != false) return;
      unawaited(() async {
        try {
          final summary = await syncWithRetry(
            userId: userIdProvider(),
            itemId: itemId,
          );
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
