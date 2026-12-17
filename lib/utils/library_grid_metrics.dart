import 'dart:math' as math;

/// Responsive measurements for the library book grid.
///
/// The tile height is derived from the cover width so book covers always keep
/// a 2:3 proportion instead of being squashed into a fixed row height. The
/// info panel below the cover grows with the user's text scale.
class LibraryGridMetrics {
  final double viewportWidth;
  final double horizontalPadding;
  final double spacing;
  final int columns;
  final double tileWidth;
  final double coverPadding;
  final double coverWidth;
  final double coverHeight;
  final double infoHeight;
  final double tileHeight;

  const LibraryGridMetrics({
    required this.viewportWidth,
    required this.horizontalPadding,
    required this.spacing,
    required this.columns,
    required this.tileWidth,
    required this.coverPadding,
    required this.coverWidth,
    required this.coverHeight,
    required this.infoHeight,
    required this.tileHeight,
  });

  static const double coverRatio = 2 / 3;

  factory LibraryGridMetrics.forWidth(
    double width, {
    double textScale = 1.0,
  }) {
    final viewportWidth = math.max(0.0, width);
    double horizontalPadding;
    double spacing;
    double targetTile;

    if (viewportWidth < 600) {
      horizontalPadding = viewportWidth < 360 ? 12 : 16;
      spacing = 12;
      targetTile = 168;
    } else if (viewportWidth < 1000) {
      horizontalPadding = 20;
      spacing = 14;
      targetTile = 178;
    } else {
      horizontalPadding = 26;
      spacing = 18;
      targetTile = 196;
    }

    final available = math.max(1.0, viewportWidth - horizontalPadding * 2);
    final columns = math.max(
      1,
      ((available + spacing) / (targetTile + spacing)).round(),
    );
    final tileWidth = (available - spacing * (columns - 1)) / columns;

    const coverPadding = 10.0;
    final coverWidth = math.max(1.0, tileWidth - coverPadding * 2);
    final coverHeight = coverWidth / coverRatio;
    final scale = textScale.clamp(1.0, 1.6).toDouble();
    final infoHeight = 88.0 + (scale - 1.0) * 34.0;
    final tileHeight = coverPadding + coverHeight + infoHeight;

    return LibraryGridMetrics(
      viewportWidth: viewportWidth,
      horizontalPadding: horizontalPadding,
      spacing: spacing,
      columns: columns,
      tileWidth: tileWidth,
      coverPadding: coverPadding,
      coverWidth: coverWidth,
      coverHeight: coverHeight,
      infoHeight: infoHeight,
      tileHeight: tileHeight,
    );
  }
}
