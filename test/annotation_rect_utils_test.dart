import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/annotation_rect_utils.dart';

void main() {
  group('fittedImageRect', () {
    test('centers a wide image inside a portrait box', () {
      final rect = fittedImageRect(const Size(1600, 800), const Size(800, 800));
      expect(rect, const Rect.fromLTWH(0, 200, 800, 400));
    });

    test('centers a tall image inside a landscape box', () {
      final rect = fittedImageRect(const Size(600, 1200), const Size(1000, 800));
      expect(rect.left, closeTo(300, 1e-9));
      expect(rect.top, 0);
      expect(rect.width, closeTo(400, 1e-9));
      expect(rect.height, closeTo(800, 1e-9));
    });

    test('returns an empty rect for invalid sizes', () {
      expect(fittedImageRect(Size.zero, const Size(100, 100)), Rect.zero);
      expect(fittedImageRect(const Size(100, 100), Size.zero), Rect.zero);
    });
  });

  group('normalizeRectWithin', () {
    const page = Rect.fromLTWH(100, 50, 800, 600);

    test('maps and clamps the selection relative to the page rect', () {
      final normalized = normalizeRectWithin(
          const Rect.fromLTWH(180, 110, 400, 300), page);
      expect(normalized, hasLength(4));
      expect(normalized[0], closeTo(0.1, 1e-9));
      expect(normalized[1], closeTo(0.1, 1e-9));
      expect(normalized[2], closeTo(0.6, 1e-9));
      expect(normalized[3], closeTo(0.6, 1e-9));
    });

    test('clips selections that extend outside the page', () {
      final normalized = normalizeRectWithin(
          const Rect.fromLTWH(-50, 0, 1000, 900), page);
      expect(normalized, [0.0, 0.0, 1.0, 1.0]);
    });

    test('round-trips through normalizedRectAt', () {
      const selection = Rect.fromLTWH(260, 170, 320, 180);
      final normalized = normalizeRectWithin(selection, page);
      final rect = normalizedRectAt(normalized, 0, pageRect: page);
      expect(rect.left, closeTo(selection.left, 1e-6));
      expect(rect.top, closeTo(selection.top, 1e-6));
      expect(rect.right, closeTo(selection.right, 1e-6));
      expect(rect.bottom, closeTo(selection.bottom, 1e-6));
    });

    test('returns an empty list for empty selections or pages', () {
      expect(normalizeRectWithin(Rect.zero, page), isEmpty);
      expect(
        normalizeRectWithin(
            const Rect.fromLTWH(120, 60, 50, 50), Rect.zero),
        isEmpty,
      );
      expect(
        normalizeRectWithin(
            const Rect.fromLTWH(10, 10, 50, 50), page),
        isEmpty,
      );
    });
  });
}
