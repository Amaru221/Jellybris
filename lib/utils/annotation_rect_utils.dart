// Geometry helpers shared by image-based readers (CBZ/CBR) and annotations.
//
// Selection rectangles are stored normalized to the rendered page/image area
// as [left, top, right, bottom] in the 0..1 range (top-left origin).

import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment, BoxFit, applyBoxFit;

/// Computes where an image of [imageSize] is drawn when fitted with
/// [BoxFit.contain] inside [boxSize] (centered).
Rect fittedImageRect(Size imageSize, Size boxSize) {
  if (imageSize.isEmpty || boxSize.isEmpty) return Rect.zero;
  final fitted = applyBoxFit(BoxFit.contain, imageSize, boxSize);
  return Alignment.center.inscribe(fitted.destination, Offset.zero & boxSize);
}

/// Normalizes [selection] relative to [pageRect], clamping it to the page.
/// Returns an empty list when the selection or the page is empty.
List<double> normalizeRectWithin(Rect selection, Rect pageRect) {
  if (pageRect.width <= 0 || pageRect.height <= 0) return const [];
  final clipped = selection.intersect(pageRect);
  if (clipped.width <= 0 || clipped.height <= 0) return const [];
  final left = ((clipped.left - pageRect.left) / pageRect.width).clamp(0.0, 1.0);
  final top = ((clipped.top - pageRect.top) / pageRect.height).clamp(0.0, 1.0);
  final right =
      ((clipped.right - pageRect.left) / pageRect.width).clamp(0.0, 1.0);
  final bottom =
      ((clipped.bottom - pageRect.top) / pageRect.height).clamp(0.0, 1.0);
  return [left, top, right, bottom];
}

/// Maps the normalized rectangle at [offset] in [rects] into [pageRect].
Rect normalizedRectAt(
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
