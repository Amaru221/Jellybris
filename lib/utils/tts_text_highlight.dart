// Helpers to locate a spoken TTS sentence inside extracted page text and turn
// its character boxes into normalized highlight rectangles for the PDF page
// overlay.

import 'dart:math' as math;

class TextMatchRange {
  final int start;
  final int end;

  const TextMatchRange(this.start, this.end);

  @override
  String toString() => 'TextMatchRange($start, $end)';
}

typedef PdfCharBox = ({double left, double top, double right, double bottom});

String normalizeTextForMatch(String input) {
  return input
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .replaceAll('\u00A0', ' ')
      .replaceAll('\u202F', ' ')
      .replaceAll(
          RegExp(r'[\u00AD\u200B-\u200D\u2060\uFEFF]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Finds [target] inside [source] ignoring whitespace differences (and case as
/// fallback). Returns the range in the original [source] string so callers can
/// index per-character geometry such as PDF char boxes.
TextMatchRange? findNormalizedTextMatch(String source, String target) {
  final targetNorm = normalizeTextForMatch(target);
  if (targetNorm.isEmpty || source.isEmpty) return null;
  final chars = <String>[];
  final map = <int>[];
  var lastWasSpace = true;
  for (var i = 0; i < source.length; i++) {
    final ch = source[i];
    final code = ch.codeUnitAt(0);
    if (ch == '\u00AD' ||
        ch == '\u200B' ||
        ch == '\u200C' ||
        ch == '\u200D' ||
        ch == '\u2060' ||
        ch == '\uFEFF') {
      continue;
    }
    if (ch == '\u00A0' ||
        ch == '\u202F' ||
        ch == '\u2007' ||
        ch == '\u2009' ||
        ch == '\u200A' ||
        code == 0x20 ||
        ch == '\n' ||
        ch == '\t' ||
        ch == '\r') {
      if (!lastWasSpace) {
        chars.add(' ');
        map.add(i);
        lastWasSpace = true;
      }
    } else {
      chars.add(ch);
      map.add(i);
      lastWasSpace = false;
    }
  }
  final normalized = chars.join();
  var index = normalized.indexOf(targetNorm);
  if (index < 0) {
    final lowerSource = normalized.toLowerCase();
    final lowerTarget = targetNorm.toLowerCase();
    if (lowerSource.length == normalized.length &&
        lowerTarget.length == targetNorm.length) {
      index = lowerSource.indexOf(lowerTarget);
    }
  }
  if (index < 0) return null;
  final last = index + targetNorm.length - 1;
  if (index >= map.length || last >= map.length) return null;
  return TextMatchRange(map[index], map[last] + 1);
}

/// Groups consecutive PDF character boxes into line rectangles and returns
/// them as a flat normalized list `[left, top, right, bottom, ...]` relative
/// to the page (0..1, top-left origin), matching the format used by
/// [pdfNormalizedRectAt] and BookAnnotation.rects.
List<double> buildHighlightRectsFromCharBoxes({
  required List<PdfCharBox> boxes,
  required int start,
  required int end,
  required double pageWidth,
  required double pageHeight,
}) {
  if (pageWidth <= 0 || pageHeight <= 0 || boxes.isEmpty) return const [];
  final safeStart = start.clamp(0, boxes.length);
  final safeEnd = end.clamp(0, boxes.length);
  if (safeEnd <= safeStart) return const [];
  final lines = <List<double>>[];
  for (var i = safeStart; i < safeEnd; i++) {
    final box = boxes[i];
    final width = box.right - box.left;
    final height = box.top - box.bottom;
    if (width <= 0 || height <= 0) continue;
    if (lines.isEmpty) {
      lines.add([box.left, box.top, box.right, box.bottom]);
      continue;
    }
    final current = lines.last;
    final overlap =
        math.min(current[1], box.top) - math.max(current[3], box.bottom);
    final currentCenter = (current[1] + current[3]) / 2;
    final boxCenter = (box.top + box.bottom) / 2;
    final sameLine = overlap > 0 ||
        (currentCenter - boxCenter).abs() < height * 0.55;
    if (sameLine) {
      current[0] = math.min(current[0], box.left);
      current[1] = math.max(current[1], box.top);
      current[2] = math.max(current[2], box.right);
      current[3] = math.min(current[3], box.bottom);
    } else {
      lines.add([box.left, box.top, box.right, box.bottom]);
    }
  }
  final rects = <double>[];
  for (final line in lines) {
    final left = (line[0] / pageWidth).clamp(0.0, 1.0).toDouble();
    final right = (line[2] / pageWidth).clamp(0.0, 1.0).toDouble();
    final top = ((pageHeight - line[1]) / pageHeight).clamp(0.0, 1.0).toDouble();
    final bottom =
        ((pageHeight - line[3]) / pageHeight).clamp(0.0, 1.0).toDouble();
    if (left < right && top < bottom) {
      rects.addAll([left, top, right, bottom]);
    }
  }
  return rects;
}
