import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/download_preparer.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'test_bootstrap.dart';

Entry _downloadedEntry({
  required String id,
  required String title,
  required String folderPath,
  required String filePath,
}) =>
    Entry(
      id: id,
      title: title,
      description: '',
      imagePath: '',
      releaseDate: '',
      path: 'book.epub',
      url: 'http://jellyfin.local:8096',
      tags: const [],
      rating: -1,
      downloaded: true,
      folderPath: folderPath,
      filePath: filePath,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late String sharedRoot;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('jb_shared_cache');
    sharedRoot = p.join(tempDir.path, 'shared');
    SharedDownloadCache.rootOverride = sharedRoot;
    SharedPreferences.setMockInitialValues({
      'ServerId': 'server-1',
      'server': 'http://jellyfin.local:8096',
      'jellybris.profiles.active': 'alice',
    });
  });

  tearDown(() async {
    SharedDownloadCache.rootOverride = null;
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('finds cached book and deletes files only after last profile releases',
      () async {
    final folderName = downloadFolderName('book-1', 'Shared Book');
    final cachedDir = Directory(p.join(sharedRoot, 'server-1', folderName));
    await cachedDir.create(recursive: true);
    final cachedFile = File(p.join(cachedDir.path, 'book.epub'));
    await cachedFile.writeAsString('ebook-bytes');

    final found = await SharedDownloadCache.instance.findCachedDownload(
      entryId: 'book-1',
      title: 'Shared Book',
      remoteName: 'book.epub',
    );
    expect(found, isNotNull);
    expect(found!.folderPath, cachedDir.path);
    expect(found.filePath, cachedFile.path);

    await SharedDownloadCache.instance
        .addReference(cachedDir.path, profileId: 'alice');
    await SharedDownloadCache.instance
        .addReference(cachedDir.path, profileId: 'bob');

    // Alice removes her download: Bob still has it, files must stay.
    await SharedDownloadCache.instance.release(
      cachedDir.path,
      profileId: 'alice',
      extraFiles: [cachedFile.path],
    );
    expect(cachedDir.existsSync(), isTrue);
    expect(cachedFile.existsSync(), isTrue);
    expect(
      await SharedDownloadCache.instance
          .hasOtherReferences(cachedDir.path, 'bob'),
      isFalse,
    );

    // Bob removes the last reference: physical files are deleted.
    await SharedDownloadCache.instance.release(
      cachedDir.path,
      profileId: 'bob',
      extraFiles: [cachedFile.path],
    );
    expect(cachedDir.existsSync(), isFalse);
  });

  test('migrates legacy downloads and deduplicates copies across profiles',
      () async {
    final isarDir = p.join(tempDir.path, 'isar');
    await Directory(isarDir).create(recursive: true);
    final isar = await Isar.open(profileSchemas, directory: isarDir);
    final canonicalDir = p.join(
      sharedRoot,
      'server-1',
      downloadFolderName('book-1', 'Shared Book'),
    );

    // Alice's legacy download in a per-profile folder.
    final aliceOldDir =
        Directory(p.join(tempDir.path, 'alice', 'Shared Book_a'));
    await aliceOldDir.create(recursive: true);
    final aliceOldFile = File(p.join(aliceOldDir.path, 'book.epub'));
    await aliceOldFile.writeAsString('shared ebook bytes');
    await isar.writeTxn(() => isar.entrys.put(_downloadedEntry(
          id: 'book-1',
          title: 'Shared Book',
          folderPath: aliceOldDir.path,
          filePath: aliceOldFile.path,
        )));

    final migrated = await SharedDownloadCache.instance.migrateProfileDownloads(
      isar,
      profileId: 'alice',
    );
    expect(migrated, 1);
    final afterAlice =
        await isar.entrys.where().idEqualTo('book-1').findFirst();
    expect(afterAlice!.folderPath, canonicalDir);
    expect(File(afterAlice.filePath).existsSync(), isTrue);
    expect(Directory(canonicalDir).existsSync(), isTrue);
    expect(aliceOldDir.existsSync(), isFalse);

    // Bob has an old duplicate of the same book in his own folder.
    final bobOldDir = Directory(p.join(tempDir.path, 'bob', 'Shared Book_b'));
    await bobOldDir.create(recursive: true);
    final bobOldFile = File(p.join(bobOldDir.path, 'book.epub'));
    await bobOldFile.writeAsString('shared ebook bytes');
    afterAlice
      ..folderPath = bobOldDir.path
      ..filePath = bobOldFile.path;
    await isar.writeTxn(() => isar.entrys.put(afterAlice));

    final migratedBob =
        await SharedDownloadCache.instance.migrateProfileDownloads(
      isar,
      profileId: 'bob',
    );
    expect(migratedBob, 1);
    final afterBob = await isar.entrys.where().idEqualTo('book-1').findFirst();
    expect(afterBob!.folderPath, canonicalDir);
    expect(bobOldDir.existsSync(), isFalse);
    expect(Directory(canonicalDir).existsSync(), isTrue);

    // Both profiles reference the same single cached copy.
    await SharedDownloadCache.instance.release(
      canonicalDir,
      profileId: 'alice',
      extraFiles: [afterBob.filePath],
    );
    expect(Directory(canonicalDir).existsSync(), isTrue);
    await SharedDownloadCache.instance.release(
      canonicalDir,
      profileId: 'bob',
      extraFiles: [afterBob.filePath],
    );
    expect(Directory(canonicalDir).existsSync(), isFalse);

    await isar.close(deleteFromDisk: true);
  });
}
