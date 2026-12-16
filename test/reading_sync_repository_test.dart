import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/services/reading_sync_merge.dart';
import 'package:jellybris/services/reading_sync_repository.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;
  late DateTime now;
  late ReadingSyncRepository repository;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_reading_sync_repo');
    isar = await Isar.open(
      [ReadingProgressLocalSchema, ClientDataBlobLocalSchema, EntrySchema],
      directory: tempDir.path,
    );
  });

  tearDownAll(() async {
    await isar.close(deleteFromDisk: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  setUp(() async {
    now = DateTime.utc(2026, 12, 16, 10);
    await isar.writeTxn(() async {
      await isar.readingProgressLocals.clear();
      await isar.clientDataBlobLocals.clear();
      await isar.entrys.clear();
    });
    repository = ReadingSyncRepository(isar, clock: () => now);
  });

  test('local progress persists, queues pending and marks synced', () async {
    final saved = await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item,
        percentage: 42.5,
        position: 'epubcfi(/6/4!/4/2/1:5)',
        chapterIndex: 3,
        chapterTitle: 'Chapter Four',
        currentPage: 10,
        totalPages: 40,
        deviceId: 'device-1',
        lastReadAt: now,
        updatedAt: now,
      ),
    );
    expect(saved.percentage, 42.5);
    expect(saved.chapterTitle, 'Chapter Four');
    expect(await repository.pendingProgressCount(_user), 1);
    expect(await repository.pendingCount(_user), 1);
    expect((await repository.getProgress(_user, _item))!.position,
        'epubcfi(/6/4!/4/2/1:5)');

    final server = saved.copyWith(updatedAt: now, revision: 2);
    await repository.markProgressSynced(_user, server);
    expect(await repository.pendingProgressCount(_user), 0);
    final record = await repository.getProgressRecord(_user, _item);
    expect(record!.dirty, isFalse);
    expect(record.revision, 2);
    expect(record.lastSyncedAt!.toUtc(), now);
  });

  test('mergeProgressConflict preserves higher progress and isFinished', () {
    final local = ReadingProgressDto(
      userId: _user,
      itemId: _item,
      percentage: 70,
      position: 'local-cfi',
      isFinished: true,
      currentPage: 7,
      totalPages: 10,
      chapterIndex: 2,
      chapterTitle: 'Local chapter',
      lastReadAt: DateTime.utc(2026, 12, 16, 9),
      updatedAt: DateTime.utc(2026, 12, 16, 9),
      revision: 1,
    );
    final server = ReadingProgressDto(
      userId: _user,
      itemId: _item,
      percentage: 60,
      position: 'server-cfi',
      isFinished: false,
      currentPage: 6,
      totalPages: 10,
      chapterIndex: 1,
      chapterTitle: 'Server chapter',
      lastReadAt: DateTime.utc(2026, 12, 16, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    );

    final merged = mergeProgressConflict(local, server, now);
    expect(merged.percentage, 70);
    expect(merged.position, 'local-cfi');
    expect(merged.chapterTitle, 'Local chapter');
    expect(merged.isFinished, isTrue);
    expect(merged.lastReadAt, now);
    expect(merged.revision, 2);
    expect(merged.deviceId, local.deviceId);
  });

  test('resolveProgressConflict marks dirty only when local data is preserved',
      () async {
    final local = await repository.saveLocalProgress(
      userId: _user,
      progress: ReadingProgressDto(
        itemId: _item,
        percentage: 70,
        position: 'local-cfi',
        isFinished: true,
        lastReadAt: DateTime.utc(2026, 12, 16, 9),
        updatedAt: DateTime.utc(2026, 12, 16, 9),
        revision: 1,
      ),
    );
    final server = ReadingProgressDto(
      userId: _user,
      itemId: _item,
      percentage: 60,
      position: 'server-cfi',
      isFinished: false,
      lastReadAt: DateTime.utc(2026, 12, 16, 10),
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    );

    final resolved = await repository.resolveProgressConflict(
      userId: _user,
      local: local,
      server: server,
    );
    expect(resolved.percentage, 70);
    expect(resolved.isFinished, isTrue);
    expect(await repository.pendingProgressCount(_user), 1);
    final record = await repository.getProgressRecord(_user, _item);
    expect(record!.dirty, isTrue);
    expect(record.conflict, isTrue);

    final behindLocal = ReadingProgressDto(
      itemId: _item,
      percentage: 30,
      position: 'old-cfi',
      isFinished: false,
      lastReadAt: DateTime.utc(2026, 12, 16, 8),
      updatedAt: DateTime.utc(2026, 12, 16, 8),
      revision: 1,
    );
    final clean = await repository.resolveProgressConflict(
      userId: _user,
      local: behindLocal,
      server: server,
    );
    expect(clean.percentage, 60);
    expect(await repository.pendingProgressCount(_user), 0);
    expect(
        (await repository.getProgressRecord(_user, _item))!.conflict, isFalse);
  });

  test('mergeBlobJson merges objects and lists without dropping local data',
      () {
    final merged = mergeBlobJson(
      <String, dynamic>{
        'theme': 'dark',
        'localOnly': true,
        'nested': <String, dynamic>{'a': 1, 'b': 2},
        'marks': <dynamic>['local-1', 'shared'],
      },
      <String, dynamic>{
        'theme': 'sepia',
        'serverOnly': 'yes',
        'nested': <String, dynamic>{'b': 3, 'c': 4},
        'marks': <dynamic>['server-1', 'shared'],
      },
    ) as Map<String, dynamic>;
    expect(merged['theme'], 'sepia');
    expect(merged['localOnly'], isTrue);
    expect(merged['serverOnly'], 'yes');
    final nested = merged['nested'] as Map<String, dynamic>;
    expect(nested['a'], 1);
    expect(nested['b'], 3);
    expect(nested['c'], 4);
    expect(merged['marks'], ['server-1', 'shared', 'local-1']);
  });

  test('local blobs persist, queue pending, conflict merge and mark synced',
      () async {
    final saved = await repository.saveLocalBlob(
      userId: _user,
      blob: ClientDataBlobDto(
        itemId: _item,
        data: <String, dynamic>{'theme': 'dark', 'localOnly': true},
        deviceId: 'device-1',
        updatedAt: DateTime.utc(2026, 12, 16, 9),
        serverUpdatedAt: DateTime.utc(2026, 12, 16, 9),
        revision: 1,
      ),
    );
    expect(saved.data, isA<Map>());
    expect(await repository.pendingBlobCount(_user), 1);
    expect(await repository.pendingCount(_user), 1);

    final server = ClientDataBlobDto(
      itemId: _item,
      data: <String, dynamic>{'theme': 'sepia', 'serverOnly': true},
      deviceId: 'other-device',
      updatedAt: DateTime.utc(2026, 12, 16, 10),
      serverUpdatedAt: DateTime.utc(2026, 12, 16, 10),
      revision: 2,
    );
    final resolved = await repository.resolveBlobConflict(
      userId: _user,
      local: saved,
      server: server,
    );
    final data = resolved.data as Map<String, dynamic>;
    expect(data['theme'], 'sepia');
    expect(data['localOnly'], isTrue);
    expect(data['serverOnly'], isTrue);
    expect(await repository.pendingBlobCount(_user), 1);
    final pending = await repository.pendingBlobs(_user);
    expect(pending.single.conflict, isTrue);

    await repository.markBlobSynced(_user, server.copyWith(revision: 3));
    expect(await repository.pendingBlobCount(_user), 0);
    final stored = await repository.getBlob(_user, _item);
    expect((stored!.data as Map)['theme'], 'sepia');
    expect(stored.revision, 3);
  });

  test('applyProgressToEntry updates local reading position', () async {
    final entry = Entry(
      id: _item,
      title: 'Book',
      description: '',
      imagePath: '',
      releaseDate: '',
      path: '',
      url: '',
      tags: const [],
      rating: 0,
      downloaded: true,
      folderPath: '',
      filePath: '',
    );
    await isar.writeTxn(() => isar.entrys.put(entry));

    await repository.applyProgressToEntry(
      _item,
      ReadingProgressDto(
        itemId: _item,
        percentage: 75,
        position: 'epubcfi(/6/8!/4/2/1:0)',
        currentPage: 12,
        totalPages: 40,
        updatedAt: now,
      ),
    );

    final reloaded = await isar.entrys.where().idEqualTo(_item).findFirst();
    expect(reloaded!.progress, 75);
    expect(reloaded.epubCfi, 'epubcfi(/6/8!/4/2/1:0)');
    expect(reloaded.pageNum, 12);
  });
}
