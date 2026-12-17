import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/tts_text_highlight.dart';

void main() {
  group('findNormalizedTextMatch', () {
    test('finds a sentence ignoring line breaks and extra whitespace', () {
      const source = 'Capítulo 1\n\nHola,   mundo.\nEsto es una prueba.';
      final match =
          findNormalizedTextMatch(source, 'Hola, mundo. Esto es una prueba.');
      expect(match, isNotNull);
      expect(source.substring(match!.start, match.end),
          'Hola,   mundo.\nEsto es una prueba.');
    });

    test('matches case-insensitively as fallback', () {
      const source = 'El Quijote de la Mancha.';
      final match = findNormalizedTextMatch(source, 'el quijote de la mancha.');
      expect(match, isNotNull);
      expect(source.substring(match!.start, match.end),
          'El Quijote de la Mancha.');
    });

    test('returns null when the text is not present', () {
      expect(findNormalizedTextMatch('Hola mundo', 'otra frase'), isNull);
      expect(findNormalizedTextMatch('Hola mundo', '   '), isNull);
      expect(findNormalizedTextMatch('', 'hola'), isNull);
    });

    test('supports PDF line breaks and soft hyphens', () {
      const source = 'Una frase que se parte\nen dos líneas con gui\u00ADón.';
      final match =
          findNormalizedTextMatch(source, 'Una frase que se parte en dos líneas con guión.');
      expect(match, isNotNull);
      expect(source.substring(match!.start, match.end),
          'Una frase que se parte\nen dos líneas con gui\u00ADón.');
    });
  });

  group('buildHighlightRectsFromCharBoxes', () {
    // PDF coordinates: top >= bottom, origin bottom-left.
    final boxes = <PdfCharBox>[
      (left: 10, top: 90, right: 20, bottom: 80),
      (left: 20, top: 90, right: 30, bottom: 80),
      (left: 35, top: 90, right: 45, bottom: 80),
      (left: 10, top: 70, right: 20, bottom: 60),
      (left: 20, top: 70, right: 30, bottom: 60),
    ];

    test('groups characters into normalized line rectangles', () {
      final rects = buildHighlightRectsFromCharBoxes(
        boxes: boxes,
        start: 0,
        end: 5,
        pageWidth: 100,
        pageHeight: 100,
      );
      expect(rects.length, 8);
      // First line: left 10/100, top (100-90)/100, right 45/100, bottom (100-80)/100.
      expect(rects.sublist(0, 4), [closeTo(0.10, 1e-9), closeTo(0.10, 1e-9), closeTo(0.45, 1e-9), closeTo(0.20, 1e-9)]);
      expect(rects.sublist(4, 8), [closeTo(0.10, 1e-9), closeTo(0.30, 1e-9), closeTo(0.30, 1e-9), closeTo(0.40, 1e-9)]);
    });

    test('returns empty for invalid range, empty boxes or invalid page size', () {
      expect(
          buildHighlightRectsFromCharBoxes(
              boxes: boxes,
              start: 2,
              end: 2,
              pageWidth: 100,
              pageHeight: 100),
          isEmpty);
      expect(
          buildHighlightRectsFromCharBoxes(
              boxes: const [],
              start: 0,
              end: 1,
              pageWidth: 100,
              pageHeight: 100),
          isEmpty);
      expect(
          buildHighlightRectsFromCharBoxes(
              boxes: boxes,
              start: 0,
              end: 5,
              pageWidth: 0,
              pageHeight: 100),
          isEmpty);
    });
  });
}
