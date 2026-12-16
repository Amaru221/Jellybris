import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/annotation_id.dart';

void main() {
  test('newAnnotationId generates valid unique UUID v4 values', () {
    final ids = <String>{};
    for (var i = 0; i < 500; i++) {
      final id = newAnnotationId();
      expect(isValidAnnotationUuid(id), isTrue, reason: id);
      expect(
        RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
            .hasMatch(id),
        isTrue,
        reason: id,
      );
      expect(ids.add(id), isTrue);
    }
  });

  test('newAnnotationId accepts an injectable Random for deterministic values',
      () {
    final id = newAnnotationId(random: Random(42));
    expect(isValidAnnotationUuid(id), isTrue);
    expect(id, newAnnotationId(random: Random(42)));
  });

  test('isValidAnnotationUuid rejects legacy, empty and malformed ids', () {
    expect(isValidAnnotationUuid('ann-18f9-1234'), isFalse);
    expect(isValidAnnotationUuid(''), isFalse);
    expect(isValidAnnotationUuid('not-a-uuid'), isFalse);
    expect(
      isValidAnnotationUuid('00000000-0000-0000-0000-000000000000'),
      isFalse,
    );
    expect(
      isValidAnnotationUuid('00000000-0000-0000-0000-000000000001'),
      isTrue,
    );
  });
}
