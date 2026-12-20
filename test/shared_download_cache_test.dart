import 'dart:convert';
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

  test('concurrent addReference calls do not lose profile references',
      () async {
    final cachedDir =
        Directory(p.join(sharedRoot, 'server-1', 'book-concurrent'));
    await cachedDir.create(recursive: true);
    await File(p.join(cachedDir.path, 'book.epub')).writeAsString('bytes');

    final profiles = List<String>.generate(20, (i) => 'profile-$i');
    await Future.wait(profiles.map((pid) => SharedDownloadCache.instance
        .addReference(cachedDir.path, profileId: pid)));

    final refsFile = File(p.join(sharedRoot, '.refs.json'));
    final refs = Map<String, dynamic>.from(
        jsonDecode(await refsFile.readAsString()) as Map);
    final stored = List<String>.from(refs[p.normalize(cachedDir.path)] as List);
    expect(stored.toSet(), profiles.toSet());
    expect(stored, hasLength(profiles.length));

    // Releasing all but the last keeps the files; the last one deletes them.
    for (var i = 0; i < profiles.length - 1; i++) {
      await SharedDownloadCache.instance
          .release(cachedDir.path, profileId: profiles[i]);
    }
    expect(cachedDir.existsSync(), isTrue);
    await SharedDownloadCache.instance
        .release(cachedDir.path, profileId: profiles.last);
    expect(cachedDir.existsSync(), isFalse);
  });

  test('corrupt or missing refs file never deletes a shared folder', () async {
    final cachedDir = Directory(p.join(sharedRoot, 'server-1', 'book-corrupt'));
    await cachedDir.create(recursive: true);
    final cachedFile = File(p.join(cachedDir.path, 'book.epub'));
    await cachedFile.writeAsString('ebook-bytes');
    await SharedDownloadCache.instance
        .addReference(cachedDir.path, profileId: 'alice');
    await SharedDownloadCache.instance
        .addReference(cachedDir.path, profileId: 'bob');

    final refsFile = File(p.join(sharedRoot, '.refs.json'));
    await refsFile.writeAsString('{not valid json');

    await SharedDownloadCache.instance.release(
      cachedDir.path,
      profileId: 'alice',
      extraFiles: [cachedFile.path],
    );
    expect(cachedDir.existsSync(), isTrue);
    expect(cachedFile.existsSync(), isTrue);

    // A missing refs file is also treated conservatively.
    if (await refsFile.exists()) await refsFile.delete();
    await SharedDownloadCache.instance.release(
      cachedDir.path,
      profileId: 'bob',
      extraFiles: [cachedFile.path],
    );
    expect(cachedDir.existsSync(), isTrue);
    expect(cachedFile.existsSync(), isTrue);
  });

  test('findCachedDownload rejects missing, empty or invalid cached files',
      () async {
    final folderName = downloadFolderName('book-missing', 'Missing Book');
    final cachedDir = Directory(p.join(sharedRoot, 'server-1', folderName));
    await cachedDir.create(recursive: true);

    // Empty folder -> no cached download.
    expect(
      await SharedDownloadCache.instance.findCachedDownload(
        entryId: 'book-missing',
        title: 'Missing Book',
        remoteName: 'book.epub',
      ),
      isNull,
    );

    // Folder with only an empty file -> no cached download.
    final emptyFile = File(p.join(cachedDir.path, 'book.epub'));
    await emptyFile.writeAsBytes(const []);
    expect(
      await SharedDownloadCache.instance.findCachedDownload(
        entryId: 'book-missing',
        title: 'Missing Book',
        remoteName: 'book.epub',
      ),
      isNull,
    );
    expect(
      await SharedDownloadCache.isValidDownload(
        folderPath: cachedDir.path,
        filePath: emptyFile.path,
      ),
      isFalse,
    );

    // Non-empty file -> valid cached download.
    await emptyFile.writeAsString('content');
    final found = await SharedDownloadCache.instance.findCachedDownload(
      entryId: 'book-missing',
      title: 'Missing Book',
      remoteName: 'book.epub',
    );
    expect(found, isNotNull);
    expect(found!.filePath, emptyFile.path);
    expect(
      await SharedDownloadCache.isValidDownload(
        folderPath: cachedDir.path,
        filePath: emptyFile.path,
      ),
      isTrue,
    );

    // A path to a non-existent file/folder is invalid.
    expect(
      await SharedDownloadCache.isValidDownload(
        folderPath: p.join(tempDir.path, 'does-not-exist'),
        filePath: p.join(tempDir.path, 'does-not-exist.epub'),
      ),
      isFalse,
    );
  });

  test('removeProfile releases only its own shared download references',
      () async {
    final docsRoot = p.join(tempDir.path, 'docs');
    profileLibraryRootOverride = docsRoot;
    await Directory(docsRoot).create(recursive: true);
    ProfileManager.instance.resetForTests();
    final existing = Isar.getInstance();
    if (existing != null) {
      try {
        await existing.close();
      } catch (_) {}
    }
    addTearDown(() async {
      profileLibraryRootOverride = null;
      ProfileManager.instance.resetForTests();
      final open = Isar.getInstance();
      if (open != null) {
        try {
          await open.close();
        } catch (_) {}
      }
    });

    final baseDataDir = p.join(tempDir.path, 'data');
    await Directory(baseDataDir).create(recursive: true);
    SharedPreferences.setMockInitialValues({
      'server': 'http://jellyfin.local:8096',
      'username': 'alice',
      'UserId': 'user-alice',
      'ServerId': 'server-1',
      'libraryPath': docsRoot,
    });
    final prefs = await SharedPreferences.getInstance();
    final alice = await ProfileManager.instance.initialize(
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    final isar = await ProfileManager.instance.openActiveDatabase(baseDataDir);

    final sharedDir = Directory(p.join(sharedRoot, 'server-1', 'book-shared'));
    final onlyDir = Directory(p.join(sharedRoot, 'server-1', 'book-only'));
    await sharedDir.create(recursive: true);
    await onlyDir.create(recursive: true);
    final sharedFile = File(p.join(sharedDir.path, 'book.epub'));
    final onlyFile = File(p.join(onlyDir.path, 'book.epub'));
    await sharedFile.writeAsString('shared');
    await onlyFile.writeAsString('only');
    await isar.writeTxn(() async {
      await isar.entrys.put(_downloadedEntry(
        id: 'book-shared',
        title: 'Shared',
        folderPath: sharedDir.path,
        filePath: sharedFile.path,
      ));
      await isar.entrys.put(_downloadedEntry(
        id: 'book-only',
        title: 'Only',
        folderPath: onlyDir.path,
        filePath: onlyFile.path,
      ));
    });
    await SharedDownloadCache.instance
        .addReference(sharedDir.path, profileId: alice.id);
    await SharedDownloadCache.instance
        .addReference(sharedDir.path, profileId: 'bob');
    await SharedDownloadCache.instance
        .addReference(onlyDir.path, profileId: alice.id);

    // Create Bob as active profile so Alice becomes inactive and removable.
    await prefs.setString('username', 'bob');
    await prefs.setString('UserId', 'user-bob');
    await prefs.setString('ServerId', 'server-1');
    await ProfileManager.instance.onLoginSuccess(
      prefs: prefs,
      baseDataDir: baseDataDir,
      password: 'bob-secret',
      device: 'Test PC',
    );

    await ProfileManager.instance.removeProfile(
      profileId: alice.id,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );

    // Alice's exclusive download is deleted; the one Bob still references stays.
    expect(onlyDir.existsSync(), isFalse);
    expect(sharedDir.existsSync(), isTrue);
    expect(sharedFile.existsSync(), isTrue);
    final refsFile = File(p.join(sharedRoot, '.refs.json'));
    final refs = Map<String, dynamic>.from(
        jsonDecode(await refsFile.readAsString()) as Map);
    final refsForShared =
        List<String>.from(refs[p.normalize(sharedDir.path)] as List);
    expect(refsForShared, contains('bob'));
    expect(refsForShared, isNot(contains(alice.id)));
    expect(
      Directory(profileDatabaseDirectory(baseDataDir, alice.id)).existsSync(),
      isFalse,
    );
  });

  test('repairs downloaded entries with missing paths from shared cache',
      () async {
    final isarDir = p.join(tempDir.path, 'isar-repair');
    await Directory(isarDir).create(recursive: true);
    final isar = await Isar.open(profileSchemas, directory: isarDir);
    final canonicalDir = p.join(
      sharedRoot,
      'server-1',
      downloadFolderName('audio-1', 'El Señor de los Anillos'),
    );
    await Directory(canonicalDir).create(recursive: true);
    final audioFile = File(p.join(
      canonicalDir,
      'El Señor de los Anillos 1- La Comunidad del Anillo.m4b',
    ));
    await audioFile.writeAsString('audio-bytes');

    await isar.writeTxn(() => isar.entrys.put(Entry(
          id: 'audio-1',
          title: 'El Señor de los Anillos',
          description: '',
          imagePath: '',
          releaseDate: '',
          path:
              '/data/audiolibros/El Señor de los Anillos 1- La Comunidad del Anillo.m4b',
          url: 'http://jellyfin.local:8096',
          tags: const [],
          rating: -1,
          downloaded: true,
          type: EntryType.audiobook,
          folderPath: '',
          filePath: '',
        )));

    final repaired = await SharedDownloadCache.instance
        .repairDownloadedEntries(isar, profileId: 'alice');
    expect(repaired, 1);
    final stored = await isar.entrys.where().idEqualTo('audio-1').findFirst();
    expect(stored!.folderPath, canonicalDir);
    expect(stored.filePath, audioFile.path);
    final refsFile = File(p.join(sharedRoot, '.refs.json'));
    final refs = Map<String, dynamic>.from(
        jsonDecode(await refsFile.readAsString()) as Map);
    expect(
      List<String>.from(refs[p.normalize(canonicalDir)] as List),
      contains('alice'),
    );

    await isar.close(deleteFromDisk: true);
  });
}
