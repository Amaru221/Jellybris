import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/utils/continue_reading.dart';

const _item1 = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
const _item2 = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

Entry _entry({
  String id = _item1,
  String title = 'Book',
  bool downloaded = false,
  double progress = 0,
  String epubCfi = '',
  int pageNum = 0,
  EntryType type = EntryType.book,
}) {
  return Entry(
    id: id,
    title: title,
    description: '',
    imagePath: '',
    releaseDate: '',
    path: 'book.epub',
    url: '',
    tags: const [],
    rating: 0,
    downloaded: downloaded,
    progress: progress,
    epubCfi: epubCfi,
    pageNum: pageNum,
    type: type,
  );
}

ReadingProgressLocal _progress({
  String itemId = _item1,
  double percentage = 40,
  String position = '',
  int currentPage = 0,
  bool isFinished = false,
  DateTime? lastReadAt,
  DateTime? updatedAt,
}) {
  final now = updatedAt ?? DateTime.utc(2026, 12, 16, 10);
  return ReadingProgressLocal(
    localKey: 'user|$itemId',
    userId: 'user',
    itemId: itemId,
    percentage: percentage,
    position: position,
    isFinished: isFinished,
    currentPage: currentPage,
    lastReadAt: lastReadAt,
    updatedAt: now,
  );
}

void main() {
  test('merges synced progress into library entries including non-downloaded',
      () {
    final entries = [
      _entry(id: _item1, title: 'Remote in progress', downloaded: false),
      _entry(id: _item2, title: 'Finished book', downloaded: true),
      _entry(
        id: 'cccccccc-cccc-cccc-cccc-cccccccccccc',
        title: 'Not started',
      ),
    ];
    final items = buildContinueReadingItems(
      entries: entries,
      progressRows: [
        _progress(
          percentage: 35,
          position: 'epubcfi(/6/4)',
          currentPage: 3,
          lastReadAt: DateTime.utc(2026, 12, 16, 11),
        ),
        _progress(
          itemId: _item2,
          percentage: 100,
          isFinished: true,
        ),
      ],
    );

    expect(items, hasLength(1));
    final item = items.single;
    expect(item.entry.title, 'Remote in progress');
    expect(item.progress, 35);
    expect(item.position, 'epubcfi(/6/4)');
    expect(item.pageNum, 3);
    expect(item.isDownloaded, isFalse);
    item.applyToEntryInMemory();
    expect(item.entry.progress, 35);
    expect(item.entry.epubCfi, 'epubcfi(/6/4)');
  });

  test('keeps local progress and sorts by latest activity then progress', () {
    final entries = [
      _entry(id: _item1, title: 'Older', progress: 80, downloaded: true),
      _entry(id: _item2, title: 'Newer', progress: 20, downloaded: true),
    ];
    final items = buildContinueReadingItems(
      entries: entries,
      progressRows: [
        _progress(
          itemId: _item1,
          percentage: 80,
          lastReadAt: DateTime.utc(2026, 12, 15),
        ),
        _progress(
          itemId: _item2,
          percentage: 20,
          lastReadAt: DateTime.utc(2026, 12, 16),
        ),
      ],
    );
    expect(items.map((e) => e.entry.id), [_item2, _item1]);
    expect(items.first.progress, 20);

    // Without sync rows, local-only progress still appears and is sorted.
    final localOnly = buildContinueReadingItems(
      entries: entries,
      progressRows: const [],
    );
    expect(localOnly.map((e) => e.entry.id), [_item1, _item2]);
  });

  test('audiobook position in milliseconds is used as saved position', () {
    final entry = _entry(
      id: _item2,
      title: 'Audio',
      type: EntryType.audiobook,
      downloaded: false,
    );
    final items = buildContinueReadingItems(
      entries: [entry],
      progressRows: [
        _progress(itemId: _item2, percentage: 12, position: '3600000'),
      ],
    );
    expect(items.single.pageNum, 3600000);
    expect(items.single.isAudio, isTrue);
  });

  test('ReadingProgressListResponse parses plugin list payload', () {
    final parsed = ReadingProgressListResponse.fromJson(<String, dynamic>{
      'items': [
        <String, dynamic>{
          'userId': '11111111-1111-1111-1111-111111111111',
          'itemId': _item1,
          'percentage': 42.5,
          'position': 'cfi',
          'isFinished': false,
          'currentPage': 2,
          'totalPages': 10,
          'chapterIndex': 1,
          'chapterTitle': 'Ch',
          'pageInChapter': 1,
          'totalPagesInChapter': 5,
          'deviceId': 'd1',
          'lastReadAt': '2026-12-16T10:00:00Z',
          'updatedAt': '2026-12-16T10:05:00Z',
          'revision': 2,
        }
      ]
    });
    expect(parsed.items.single.itemId, _item1);
    expect(parsed.items.single.percentage, 42.5);
    expect(parsed.items.single.revision, 2);
  });
}
