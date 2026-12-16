// Helpers for computing reader progress values shown in navigation bars.

/// Approximate overall progress (0..1) for the classic EPUB reader, combining
/// the current chapter number with the scroll progress inside that chapter.
double computeLegacyEpubProgress({
  required int chapterNumber,
  required double chapterProgressPercent,
  required int totalChapters,
}) {
  if (chapterNumber <= 0 || totalChapters <= 0) return 0;
  final withinChapter =
      (chapterProgressPercent.isNaN ? 0.0 : chapterProgressPercent / 100)
          .clamp(0.0, 1.0)
          .toDouble();
  final chaptersBefore = (chapterNumber - 1).clamp(0, totalChapters - 1);
  final progress = (chaptersBefore + withinChapter) / totalChapters;
  return progress.clamp(0.0, 1.0).toDouble();
}
