import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/annotation_sync_engine.dart';
import 'package:jellybris/services/annotation_sync_service.dart';

class _FakeSynchronizer implements AnnotationSynchronizer {
  int calls = 0;
  final List<Object> failures = <Object>[];
  final List<String?> itemIds = <String?>[];

  @override
  Future<AnnotationSyncSummary> sync({
    required String userId,
    String? itemId,
    bool push = true,
    DateTime? sinceOverride,
    CancelToken? cancelToken,
  }) async {
    calls++;
    itemIds.add(itemId);
    if (failures.isNotEmpty) {
      throw failures.removeAt(0);
    }
    return AnnotationSyncSummary(
      serverTime: DateTime.utc(2026, 12, 16, 10, calls),
      pulledCount: 0,
      pushedCount: 0,
      appliedCount: 0,
      conflicts: const [],
    );
  }
}

const _retryable = AnnotationApiException(
  'offline',
  kind: AnnotationApiErrorKind.networkError,
);
const _nonRetryable = AnnotationApiException(
  'invalid',
  kind: AnnotationApiErrorKind.validationError,
  statusCode: 400,
);

void main() {
  test('syncOnLogin and syncOnBookOpened delegate to the synchronizer',
      () async {
    final synchronizer = _FakeSynchronizer();
    final service = AnnotationSyncService(engine: synchronizer);

    await service.syncOnLogin(userId: 'user-1');
    await service.syncOnBookOpened(userId: 'user-1', itemId: 'item-1');

    expect(synchronizer.calls, 2);
    expect(synchronizer.itemIds, <String?>[null, 'item-1']);
  });

  test('syncWithRetry uses exponential backoff for transient errors',
      () async {
    final synchronizer = _FakeSynchronizer()
      ..failures.addAll(<Object>[_retryable, _retryable]);
    final waits = <Duration>[];
    final service = AnnotationSyncService(
      engine: synchronizer,
      maxAttempts: 3,
      initialBackoff: const Duration(seconds: 1),
      backoffMultiplier: 2.0,
      delay: (duration) async {
        waits.add(duration);
      },
    );

    final result = await service.syncOnLogin(userId: 'user-1');

    expect(result.serverTime, DateTime.utc(2026, 12, 16, 10, 3));
    expect(synchronizer.calls, 3);
    expect(waits, const <Duration>[
      Duration(seconds: 1),
      Duration(seconds: 2),
    ]);
  });

  test('syncWithRetry does not retry non-retryable errors', () async {
    final synchronizer = _FakeSynchronizer()
      ..failures.add(_nonRetryable);
    var delays = 0;
    final service = AnnotationSyncService(
      engine: synchronizer,
      maxAttempts: 3,
      delay: (duration) async {
        delays++;
      },
    );

    await expectLater(
      service.syncOnLogin(userId: 'user-1'),
      throwsA(same(_nonRetryable)),
    );
    expect(synchronizer.calls, 1);
    expect(delays, 0);
  });

  test('syncWithRetry stops after maxAttempts and rethrows last error',
      () async {
    final synchronizer = _FakeSynchronizer()
      ..failures.addAll(<Object>[_retryable, _retryable, _retryable]);
    final waits = <Duration>[];
    final service = AnnotationSyncService(
      engine: synchronizer,
      maxAttempts: 3,
      initialBackoff: const Duration(milliseconds: 100),
      delay: (duration) async {
        waits.add(duration);
      },
    );

    await expectLater(
      service.syncOnLogin(userId: 'user-1'),
      throwsA(isA<AnnotationApiException>()),
    );
    expect(synchronizer.calls, 3);
    expect(waits, hasLength(2));
  });

  test('startConnectivityRecovery triggers only on offline -> online',
      () async {
    final synchronizer = _FakeSynchronizer();
    final service = AnnotationSyncService(engine: synchronizer);
    final controller = StreamController<bool>();
    final errors = <Object>[];
    final subscription = service.startConnectivityRecovery(
      onlineStream: controller.stream,
      userIdProvider: () => 'user-1',
      itemId: 'item-1',
      onError: (error, stack) => errors.add(error),
    );

    controller.add(true);
    await Future<void>.delayed(Duration.zero);
    expect(synchronizer.calls, 0);

    controller.add(false);
    controller.add(true);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(synchronizer.calls, 1);
    expect(synchronizer.itemIds.single, 'item-1');

    // Consecutive online events do not retrigger.
    controller.add(true);
    await Future<void>.delayed(Duration.zero);
    expect(synchronizer.calls, 1);

    controller.add(false);
    controller.add(true);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(synchronizer.calls, 2);
    expect(errors, isEmpty);

    await subscription.cancel();
    await controller.close();
  });

  test('online connectivity helper recognizes any non-none result', () {
    expect(hasOnlineConnectivity([ConnectivityResult.none]), isFalse);
    expect(hasOnlineConnectivity([]), isFalse);
    expect(hasOnlineConnectivity([ConnectivityResult.wifi]), isTrue);
    expect(
      hasOnlineConnectivity([ConnectivityResult.none, ConnectivityResult.ethernet]),
      isTrue,
    );
  });
}
