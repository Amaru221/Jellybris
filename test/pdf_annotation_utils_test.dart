import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/pdf_annotation_utils.dart';

void main() {
  group('normalizePdfRect', () {
    test('converts PDF coordinates (bottom-left) to normalized top-left', () {
      final rect = normalizePdfRect(
        left: 60,
        top: 700,
        right: 300,
        bottom: 680,
        pageWidth: 600,
        pageHeight: 800,
      );
      expect(rect, hasLength(4));
      expect(rect[0], closeTo(0.1, 1e-9));
      expect(rect[1], closeTo(0.125, 1e-9));
      expect(rect[2], closeTo(0.5, 1e-9));
      expect(rect[3], closeTo(0.15, 1e-9));
    });

    test('orders swapped coordinates and clamps to the page', () {
      final rect = normalizePdfRect(
        left: 700,
        top: -20,
        right: -50,
        bottom: 900,
        pageWidth: 600,
        pageHeight: 800,
      );
      expect(rect, [0.0, 0.0, 1.0, 1.0]);
    });

    test('returns an empty list for invalid page sizes', () {
      expect(
        normalizePdfRect(
          left: 0,
          top: 10,
          right: 10,
          bottom: 0,
          pageWidth: 0,
          pageHeight: 100,
        ),
        isEmpty,
      );
      expect(
        normalizePdfRect(
          left: 0,
          top: 10,
          right: 10,
          bottom: 0,
          pageWidth: 100,
          pageHeight: -1,
        ),
        isEmpty,
      );
    });
  });

  group('pdfNormalizedRectAt', () {
    test('maps normalized rectangles into the rendered page rect', () {
      const pageRect = Rect.fromLTWH(20, 30, 600, 800);
      final rects = [0.1, 0.125, 0.5, 0.15, 0.2, 0.5, 0.8, 0.6];

      final first = pdfNormalizedRectAt(rects, 0, pageRect: pageRect);
      expect(first.left, closeTo(80, 1e-9));
      expect(first.top, closeTo(130, 1e-9));
      expect(first.right, closeTo(320, 1e-9));
      expect(first.bottom, closeTo(150, 1e-9));

      final second = pdfNormalizedRectAt(rects, 4, pageRect: pageRect);
      expect(second.left, closeTo(140, 1e-9));
      expect(second.top, closeTo(430, 1e-9));
      expect(second.right, closeTo(500, 1e-9));
      expect(second.bottom, closeTo(510, 1e-9));
    });

    test('returns Rect.zero for out-of-range offsets', () {
      const pageRect = Rect.fromLTWH(0, 0, 100, 100);
      expect(pdfNormalizedRectAt(const [], 0, pageRect: pageRect), Rect.zero);
      expect(
        pdfNormalizedRectAt(const [0.1, 0.1, 0.2, 0.2], 4,
            pageRect: pageRect),
        Rect.zero,
      );
    });

    test('round-trips a PDF rectangle through normalization', () {
      final normalized = normalizePdfRect(
        left: 72,
        top: 720,
        right: 540,
        bottom: 690,
        pageWidth: 612,
        pageHeight: 792,
      );
      const pageRect = Rect.fromLTWH(0, 0, 612, 792);
      final rect = pdfNormalizedRectAt(normalized, 0, pageRect: pageRect);
      expect(rect.left, closeTo(72, 1e-6));
      expect(rect.top, closeTo(72, 1e-6));
      expect(rect.right, closeTo(540, 1e-6));
      expect(rect.bottom, closeTo(102, 1e-6));
    });
  });
}
