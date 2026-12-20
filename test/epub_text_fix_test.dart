import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/epub_text_fix.dart';

List<String> _linesOf(String text, double maxWidth, double fontSize) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontSize: fontSize, height: 1.25),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);
  final metrics = painter.computeLineMetrics();
  final result = <String>[];
  double y = 0;
  for (final m in metrics) {
    final cy = y + m.height / 2;
    final start = painter.getPositionForOffset(Offset(0.01, cy)).offset;
    final end = painter.getPositionForOffset(Offset(maxWidth - 0.01, cy)).offset;
    result.add(text.substring(start, end).trim());
    y += m.height;
  }
  return result;
}

void main() {
  group('protectDialogueDashes', () {
    test('joins opening dialogue dashes to the following word', () {
      expect(
        protectDialogueDashes('—¿Dónde vas? —me preguntó mamá.'),
        '—\u2060¿Dónde vas? —\u2060me preguntó mamá.',
      );
    });

    test('joins closing incise dashes to adjacent characters only', () {
      expect(
        protectDialogueDashes('—dijo él—. Pipper lo sabía.'),
        '—\u2060dijo él\u2060—\u2060. Pipper lo sabía.',
      );
      expect(
        protectDialogueDashes('—Pues no estabas —contesté yo.'),
        '—\u2060Pues no estabas —\u2060contesté yo.',
      );
    });

    test('leaves dashes surrounded by spaces or at boundaries alone', () {
      expect(protectDialogueDashes('— '), '— ');
      expect(protectDialogueDashes('texto — texto'), 'texto — texto');
      expect(protectDialogueDashes('final —'), 'final —');
      expect(protectDialogueDashes('sin rayas'), 'sin rayas');
    });

    test('is idempotent', () {
      const input = '—Hola —dijo—. Adiós.';
      final once = protectDialogueDashes(input);
      expect(protectDialogueDashes(once), once);
    });

    test('stripWordJoiners restores the visible text', () {
      const input = '—El Sueño de una Noche de Verano. —Con esta frase—. Fin.';
      final protected = protectDialogueDashes(input);
      expect(protected, isNot(input));
      expect(stripWordJoiners(protected), input);
      expect(stripWordJoiners('sin joiners'), 'sin joiners');
    });
  });

  group('Flutter line layout', () {
    const paragraph =
        '—Pues me pareció que no estabas —contesté yo cerrando el cuello de mi camisa para hacer algo prudente en contraposición a mi atrevimiento anterior.';

    test('without the fix an opening dash can be left on the previous line', () {
      // Sanity check of the bug using the same metrics as the test that
      // reproduces it (Ahem font at 320 px / 18 px).
      final lines = _linesOf(paragraph, 320, 18);
      expect(lines.any((l) => l.endsWith('—')), isTrue);
    });

    test('protected dashes stay attached to their sentence', () {
      final protected = protectDialogueDashes(paragraph);
      for (final width in [260.0, 320.0, 360.0, 600.0]) {
        for (final size in [16.0, 18.0, 22.0]) {
          final lines = _linesOf(protected, width, size);
          final dashEnded =
              lines.where((l) => l.endsWith('—')).toList();
          expect(dashEnded, isEmpty,
              reason: 'width=$width size=$size lines=$lines');
          // The dash and "contesté" always stay on the same line.
          expect(
            lines.any((l) => l.contains('—\u2060contesté')),
            isTrue,
            reason: 'width=$width size=$size lines=$lines',
          );
        }
      }
    });
  });
}
