// Geometry helpers for PDF annotations.
//
// Highlights are stored in [BookAnnotation.rects] as a flat list of normalized
// rectangles [left, top, right, bottom, ...] where every coordinate is in the
// 0..1 range relative to the page (top-left origin). The conversion between
// PDF page coordinates (points, bottom-left origin) and normalized rectangles
// lives here so it can be unit tested without a PDF document.

import 'dart:ui' show Rect;

/// Converts a PDF page rectangle (points, bottom-left origin) to a normalized
/// [left, top, right, bottom] rectangle in the 0..1 range. Returns an empty
/// list when the page dimensions are invalid.
List<double> normalizePdfRect({
  required double left,
  required double top,
  required double right,
  required double bottom,
  required double pageWidth,
  required double pageHeight,
}) {
  if (pageWidth <= 0 || pageHeight <= 0) return const [];
  final l = (left / pageWidth).clamp(0.0, 1.0);
  final r = (right / pageWidth).clamp(0.0, 1.0);
  final t = ((pageHeight - top) / pageHeight).clamp(0.0, 1.0);
  final b = ((pageHeight - bottom) / pageHeight).clamp(0.0, 1.0);
  return [
    l < r ? l : r,
    t < b ? t : b,
    l < r ? r : l,
    t < b ? b : t,
  ];
}

/// Reads the normalized rectangle starting at [offset] in [rects] and maps it
/// into [pageRect] (for example the page rectangle in the viewer).
Rect pdfNormalizedRectAt(
  List<double> rects,
  int offset, {
  required Rect pageRect,
}) {
  if (offset < 0 || offset + 3 >= rects.length) return Rect.zero;
  final left = pageRect.left + rects[offset] * pageRect.width;
  final top = pageRect.top + rects[offset + 1] * pageRect.height;
  final right = pageRect.left + rects[offset + 2] * pageRect.width;
  final bottom = pageRect.top + rects[offset + 3] * pageRect.height;
  return Rect.fromLTRB(left, top, right, bottom);
}
