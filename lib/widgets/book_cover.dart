// Book cover artwork with a book-spine treatment and an elegant typographic
// fallback when the server has no cover image.

import 'dart:io';

import 'package:fancy_shimmer_image/fancy_shimmer_image.dart';
import 'package:material_ui/material_ui.dart';

class BookCover extends StatelessWidget {
  final String imageUrl;
  final String fallbackTitle;
  final String? fallbackSubtitle;
  final IconData? fallbackIcon;
  final double aspectRatio;
  final double borderRadius;

  const BookCover({
    super.key,
    required this.imageUrl,
    required this.fallbackTitle,
    this.fallbackSubtitle,
    this.fallbackIcon,
    this.aspectRatio = 2 / 3,
    this.borderRadius = 11,
  });

  static const _palettes = <(Color, Color, Color)>[
    (Color(0xFF1E3A5F), Color(0xFF0C1929), Color(0xFF8FC7FF)),
    (Color(0xFF3B2A55), Color(0xFF190F27), Color(0xFFD7B6FF)),
    (Color(0xFF1F4A45), Color(0xFF0B2522), Color(0xFF9CE5D6)),
    (Color(0xFF5A2A2E), Color(0xFF291014), Color(0xFFFFB4B8)),
    (Color(0xFF5A4520), Color(0xFF291E0C), Color(0xFFFFD79A)),
    (Color(0xFF23425A), Color(0xFF0C1E2C), Color(0xFF9ADBF5)),
    (Color(0xFF4A2C55), Color(0xFF23122A), Color(0xFFE9B8FF)),
    (Color(0xFF2E3A58), Color(0xFF131A2B), Color(0xFFB8C6FF)),
  ];

  int _seed() {
    var value = 7;
    for (final unit in fallbackTitle.codeUnits) {
      value = (value * 31 + unit) & 0x7fffffff;
    }
    return value;
  }

  bool get _hasRemoteImage =>
      imageUrl.isNotEmpty &&
      imageUrl.toLowerCase() != 'asset' &&
      imageUrl.contains('http');

  bool get _hasLocalImage =>
      imageUrl.isNotEmpty &&
      imageUrl.toLowerCase() != 'asset' &&
      !imageUrl.contains('http');

  Widget _fallback(BuildContext context) {
    final palette = _palettes[_seed() % _palettes.length];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.$1, palette.$2],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -28,
            right: -24,
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.$3.withValues(alpha: 0.12),
              ),
            ),
          ),
          Positioned(
            bottom: -34,
            left: -22,
            child: Container(
              width: 118,
              height: 118,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.$3.withValues(alpha: 0.16),
                  width: 14,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 2,
                  decoration: BoxDecoration(
                    color: palette.$3.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const Spacer(),
                if (fallbackIcon != null) ...[
                  Icon(
                    fallbackIcon,
                    size: 18,
                    color: palette.$3.withValues(alpha: 0.9),
                  ),
                  const SizedBox(height: 8),
                ],
                Flexible(
                  child: Text(
                    fallbackTitle,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.95),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.18,
                      letterSpacing: -0.1,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
                if ((fallbackSubtitle ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    fallbackSubtitle!.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.$3.withValues(alpha: 0.82),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Container(
                  width: 18,
                  height: 1,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.28)
                      : Colors.white.withValues(alpha: 0.38),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _image(BuildContext context) {
    final fallback = _fallback(context);
    if (_hasRemoteImage) {
      return LayoutBuilder(
        builder: (context, constraints) => FancyShimmerImage(
          imageUrl: imageUrl,
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          boxFit: BoxFit.cover,
          shimmerBaseColor: const Color(0xFF242A36),
          shimmerHighlightColor: const Color(0xFF343D4D),
          shimmerBackColor: const Color(0xFF1C2029),
          errorWidget: fallback,
        ),
      );
    }
    if (_hasLocalImage) {
      return Image.file(
        File(imageUrl),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.24),
              blurRadius: 14,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _image(context),
              // Subtle book-spine hinge on the left edge.
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: const [0.0, 0.045, 0.075, 0.16, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: 0.34),
                        Colors.black.withValues(alpha: 0.16),
                        Colors.white.withValues(alpha: 0.12),
                        Colors.transparent,
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // Soft top sheen so flat covers feel like printed paper.
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: const [0.0, 0.3, 0.62, 1.0],
                      colors: [
                        Colors.white.withValues(alpha: isDark ? 0.12 : 0.16),
                        Colors.white.withValues(alpha: 0.015),
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.10),
                      ],
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: isDark ? 0.10 : 0.22),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
