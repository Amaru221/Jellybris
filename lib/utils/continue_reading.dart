// Pure helper to build the synchronized "Continue reading" shelf by merging
// cached library entries with local/synced reading progress rows.

import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/utils/item_id.dart';

class ContinueReadingItem {
  final Entry entry;

  /// Effective reading percentage after merging remote/synced progress.
  final double progress;

  /// Effective opaque position (EPUB CFI, audiobook ms, etc.).
  final String position;

  /// Effective saved page or audiobook position in milliseconds.
  final int pageNum;

  /// Timestamp of the last read event when known.
  final DateTime? lastActivity;

  const ContinueReadingItem({
    required this.entry,
    required this.progress,
    required this.position,
    required this.pageNum,
    this.lastActivity,
  });

  bool get isDownloaded => entry.downloaded;

  bool get isAudio => entry.type == EntryType.audiobook;

  /// Applies merged values to the in-memory entry before opening details or
  /// the reader, without writing to Isar.
  void applyToEntryInMemory() {
    entry.progress = progress;
    if (position.isNotEmpty) entry.epubCfi = position;
    if (pageNum > 0) entry.pageNum = pageNum;
  }
}

List<ContinueReadingItem> buildContinueReadingItems({
  required List<Entry> entries,
  required List<ReadingProgressLocal> progressRows,
}) {
  final items = <ContinueReadingItem>[];
  for (final entry in entries) {
    if (entry.type == EntryType.folder) continue;
    ReadingProgressLocal? row;
    for (final candidate in progressRows) {
      if (sameItemId(candidate.itemId, entry.id)) {
        row = candidate;
        break;
      }
    }

    if (entry.progress >= 100) continue;
    if (row != null && (row.isFinished || row.percentage >= 100)) continue;

    var progress = entry.progress.clamp(0.0, 100.0).toDouble();
    if (row != null && row.percentage > progress) {
      progress = row.percentage.clamp(0.0, 100.0).toDouble();
    }

    var position = entry.epubCfi;
    if (row != null && row.position.isNotEmpty) {
      position = row.position;
    }

    var pageNum = entry.pageNum;
    if (row != null) {
      if (entry.type == EntryType.audiobook && row.position.isNotEmpty) {
        final savedMs = int.tryParse(row.position);
        if (savedMs != null && savedMs > pageNum) pageNum = savedMs;
      }
      if (row.currentPage > pageNum && entry.type != EntryType.audiobook) {
        pageNum = row.currentPage;
      }
    }

    final hasActivity = progress > 0 || position.isNotEmpty || pageNum > 0;
    if (!hasActivity) continue;

    items.add(ContinueReadingItem(
      entry: entry,
      progress: progress,
      position: position,
      pageNum: pageNum,
      lastActivity: row?.lastReadAt ?? row?.updatedAt,
    ));
  }

  items.sort((a, b) {
    final aTime = a.lastActivity;
    final bTime = b.lastActivity;
    if (aTime != null && bTime != null && aTime != bTime) {
      return bTime.compareTo(aTime);
    }
    if (aTime != null && bTime == null) return -1;
    if (aTime == null && bTime != null) return 1;
    final byProgress = b.progress.compareTo(a.progress);
    if (byProgress != 0) return byProgress;
    return a.entry.title.toLowerCase().compareTo(b.entry.title.toLowerCase());
  });
  return items;
}
