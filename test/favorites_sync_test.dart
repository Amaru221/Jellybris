import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/favorite_dto.dart';
import 'package:jellybris/models/favorite_local.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/services/reading_sync_api.dart';
import 'package:jellybris/services/reading_sync_repository.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _item = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('FavoriteDto parses server payload and serializes requests', () {
    final dto = FavoriteDto.fromJson(<String, dynamic>{
      'userId': _user,
      'itemId': _item,
      'isFavorite': true,
      'deviceId': 'device-1',
      'updatedAt': '2026-12-16T10:00:00.0000000Z',
      'serverUpdatedAt': '2026-12-16T10:01:00.0000000Z',
      'revision': 2,
    });

    expect(dto.userId, _user);
    expect(dto.itemId, _item);
    expect(dto.isFavorite, isTrue);
    expect(dto.deviceId, 'device-1');
    expect(dto.revision, 2);
    expect(dto.updatedAt, DateTime.utc(2026, 12, 16, 10));
    expect(dto.toRequestJson()['isFavorite'], isTrue);
    expect(dto.toBatchEntryJson()['itemId'], _item);

    final list = FavoriteListResponse.fromJson(<String, dynamic>{
      'items': [
        <String, dynamic>{
          'userId': _user,
          'itemId': _item,
          'isFavorite': false,
          'deviceId': 'device-1',
          'updatedAt': '2026-12-16T10:00:00.0000000Z',
          'serverUpdatedAt': '2026-12-16T10:01:00.0000000Z',
          'revision': 3,
        }
      ]
    });
    expect(list.items.single.isFavorite, isFalse);
    expect(favoritesBasePath, '/Jellybris/Favorites');
  });

  group('ReadingSyncRepository favorites', () {
    late Directory tempDir;
    late Isar isar;
    late DateTime now;
    late ReadingSyncRepository repository;

    setUpAll(() async {
      await ensureIsarNativeLibrary();
      tempDir = await Directory.systemTemp.createTemp('jb_favorites_sync');
      isar = await Isar.open(
        [
          FavoriteLocalSchema,
          ReadingProgressLocalSchema,
          ClientDataBlobLocalSchema,
          EntrySchema,
        ],
        directory: tempDir.path,
      );
    });

    tearDownAll(() async {
      await isar.close(deleteFromDisk: true);
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    setUp(() async {
      await isar.writeTxn(() async {
        await isar.favoriteLocals.clear();
        await isar.entrys.clear();
      });
      now = DateTime.utc(2026, 12, 16, 12);
      repository = ReadingSyncRepository(isar, clock: () => now);
    });

    test('saves local favorite, counts pending and marks synced', () async {
      final saved = await repository.saveLocalFavorite(
        userId: _user,
        favorite: FavoriteDto(
          itemId: _item,
          isFavorite: true,
          updatedAt: now,
        ),
        deviceId: 'device-1',
      );
      expect(saved.isFavorite, isTrue);
      expect(await repository.pendingFavoriteCount(_user), 1);
      expect(await repository.pendingCount(_user), 1);

      final server = await repository.markFavoriteSynced(
        _user,
        saved.copyWith(userId: _user, serverUpdatedAt: now, revision: 1),
      );
      expect(server.revision, 1);
      expect(await repository.pendingCount(_user), 0);
      expect((await repository.getFavorite(_user, _item))!.isFavorite, isTrue);
    });

    test('seeds existing local favorites once and updates Entry state',
        () async {
      await isar.writeTxn(() => isar.entrys.put(Entry(
            id: _item,
            title: 'Book',
            description: '',
            imagePath: '',
            releaseDate: '',
            path: '',
            url: '',
            tags: const [],
            rating: 0,
            isFavorited: true,
          )));

      expect(await repository.seedFavoritesFromEntries(_user), 1);
      expect(await repository.seedFavoritesFromEntries(_user), 0);
      expect(await repository.pendingFavoriteCount(_user), 1);

      await repository.applyFavoriteToEntry(_item, false);
      final entry = await isar.entrys.where().idEqualTo(_item).findFirst();
      expect(entry!.isFavorited, isFalse);
    });

    test('resolveFavoriteConflict prefers the newest client timestamp',
        () async {
      final local = FavoriteDto(
        itemId: _item,
        isFavorite: true,
        updatedAt: now,
      );
      final newerServer = FavoriteDto(
        itemId: _item,
        isFavorite: false,
        updatedAt: now.add(const Duration(minutes: 1)),
        serverUpdatedAt: now.add(const Duration(minutes: 1)),
        revision: 2,
      );
      final resolved = await repository.resolveFavoriteConflict(
        userId: _user,
        local: local,
        server: newerServer,
      );
      expect(resolved.isFavorite, isFalse);
      expect(resolved.revision, 2);
      expect(await repository.pendingFavoriteCount(_user), 0);
    });
  });
}
