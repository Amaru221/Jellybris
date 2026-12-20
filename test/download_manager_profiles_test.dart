import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'test_bootstrap.dart';

Entry _entry(String id) => Entry(
      id: id,
      title: 'Shared Book',
      description: '',
      imagePath: '',
      releaseDate: '',
      path: 'Shared Book.pdf',
      url: 'http://jellyfin.local:8096',
      tags: const [],
      rating: -1,
    );

class _SimpleAdapter implements HttpClientAdapter {
  final Uint8List payload;
  final Duration delay;

  _SimpleAdapter(this.payload, {this.delay = Duration.zero});

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final controller = StreamController<Uint8List>();
    scheduleMicrotask(() {
      controller.add(payload);
      controller.close();
    });
    return ResponseBody(
      controller.stream,
      200,
      headers: {
        Headers.contentLengthHeader: ['${payload.length}'],
        'accept-ranges': ['bytes'],
        'content-disposition': ['attachment; filename="book.pdf"'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _waitFor(
  DownloadManager manager,
  String profileId,
  String entryId,
  bool Function(DownloadTask task) predicate,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (DateTime.now().isBefore(deadline)) {
    final task = manager.taskForEntry(entryId, profileId: profileId);
    if (task != null && predicate(task)) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  final task = manager.taskForEntry(entryId, profileId: profileId);
  fail('Timed out waiting for download state. Task: ${task?.state} '
      'error: ${task?.error}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late String baseDataDir;
  late String libraryRoot;
  late SharedPreferences prefs;
  late String aliceId;
  late String bobId;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('jb_dl_profiles');
    baseDataDir = p.join(tempDir.path, 'data');
    libraryRoot = p.join(tempDir.path, 'docs');
    await Directory(baseDataDir).create(recursive: true);
    await Directory(libraryRoot).create(recursive: true);
    profileLibraryRootOverride = libraryRoot;
    SharedDownloadCache.rootOverride = p.join(tempDir.path, 'shared');
    ProfileManager.instance.resetForTests();
    SessionStore.clear();
    final existing = Isar.getInstance();
    if (existing != null) {
      try {
        await existing.close();
      } catch (_) {}
    }
    SharedPreferences.setMockInitialValues({
      'server': 'http://jellyfin.local:8096',
      'username': 'alice',
      'UserId': 'user-alice',
      'ServerId': 'server-1',
      'libraryPath': libraryRoot,
    });
    prefs = await SharedPreferences.getInstance();
    final alice = await ProfileManager.instance.initialize(
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    aliceId = alice.id;
    var isar = await ProfileManager.instance.openActiveDatabase(baseDataDir);
    await isar.writeTxn(() => isar.entrys.put(_entry('book-shared')));

    // Create Bob as a second profile with the same Jellyfin item id.
    await prefs.setString('username', 'bob');
    await prefs.setString('UserId', 'user-bob');
    await prefs.setString('ServerId', 'server-1');
    final bob = await ProfileManager.instance.onLoginSuccess(
      prefs: prefs,
      baseDataDir: baseDataDir,
      password: 'bob-secret',
      device: 'Test PC',
    );
    bobId = bob.id;
    isar = Isar.getInstance()!;
    await isar.writeTxn(() => isar.entrys.put(_entry('book-shared')));
  });

  tearDown(() async {
    profileLibraryRootOverride = null;
    SharedDownloadCache.rootOverride = null;
    SessionStore.clear();
    final existing = Isar.getInstance();
    if (existing != null) {
      try {
        await existing.close();
      } catch (_) {}
    }
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  DownloadManager newManager(_SimpleAdapter adapter) {
    final dio = Dio()..httpClientAdapter = adapter;
    return DownloadManager(
      dio: dio,
      queueFileResolver: () async => p.join(tempDir.path, 'queue.json'),
      sleep: (_) async {},
      maxRetries: 0,
    );
  }

  Future<Entry?> activeEntry() async {
    final isar = Isar.getInstance();
    if (isar == null) return null;
    return isar.entrys.where().idEqualTo('book-shared').findFirst();
  }

  test(
      'switching profile mid-download writes completion to the owner profile only',
      () async {
    final payload = Uint8List.fromList(List<int>.generate(256, (i) => i % 251));
    final manager = newManager(_SimpleAdapter(payload, delay: const Duration(milliseconds: 40)));
    addTearDown(manager.dispose);

    // Alice starts the download while she is the active profile.
    final task = await manager.enqueue(
      entryId: 'book-shared',
      title: 'Shared Book',
      url: 'http://jellyfin.local:8096/Items/book-shared/Download',
      headers: const {'Authorization': 'test'},
      profileId: aliceId,
    );

    // Switch to Bob while the download is still in flight.
    await ProfileManager.instance.switchToProfile(
      profileId: bobId,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    expect(ProfileManager.instance.activeProfileId, bobId);

    await _waitFor(manager, aliceId, 'book-shared',
        (t) => t.state == DownloadTaskState.completed);

    // Bob's database must not be contaminated by Alice's completion.
    final bobEntry = await activeEntry();
    expect(bobEntry, isNotNull);
    expect(bobEntry!.downloaded, isFalse);
    expect(bobEntry.folderPath, isEmpty);

    // Alice's database was updated even though Bob was active.
    await ProfileManager.instance.switchToProfile(
      profileId: aliceId,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    final aliceEntry = await activeEntry();
    expect(aliceEntry, isNotNull);
    expect(aliceEntry!.downloaded, isTrue);
    expect(aliceEntry.folderPath, task.targetDir);
    expect(File(p.join(aliceEntry.folderPath, 'book.pdf')).existsSync(), isTrue);

    // Reference belongs to Alice only.
    final refsFile = File(p.join(tempDir.path, 'shared', '.refs.json'));
    final refs = Map<String, dynamic>.from(
        jsonDecode(await refsFile.readAsString()) as Map);
    final refsForFolder =
        List<String>.from(refs[p.normalize(task.targetDir)] as List);
    expect(refsForFolder, contains(aliceId));
    expect(refsForFolder, isNot(contains(bobId)));
  });

  test('two profiles downloading the same item keep isolated tasks and entries',
      () async {
    final payload = Uint8List.fromList(List<int>.generate(256, (i) => i % 251));
    final manager = newManager(
        _SimpleAdapter(payload, delay: const Duration(milliseconds: 40)));
    addTearDown(manager.dispose);

    // Make Bob active; enqueue both profiles' tasks.
    await ProfileManager.instance.switchToProfile(
      profileId: bobId,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    final aliceTask = await manager.enqueue(
      entryId: 'book-shared',
      title: 'Shared Book',
      url: 'http://jellyfin.local:8096/Items/book-shared/Download',
      headers: const {'Authorization': 'test'},
      profileId: aliceId,
    );
    final bobTask = await manager.enqueue(
      entryId: 'book-shared',
      title: 'Shared Book',
      url: 'http://jellyfin.local:8096/Items/book-shared/Download',
      headers: const {'Authorization': 'test'},
      profileId: bobId,
    );

    expect(aliceTask.id, isNot(bobTask.id));
    expect(manager.taskForEntry('book-shared', profileId: aliceId)!.id,
        aliceTask.id);
    expect(manager.taskForEntry('book-shared', profileId: bobId)!.id,
        bobTask.id);
    expect(aliceTask.targetDir, isNot(bobTask.targetDir));

    await _waitFor(manager, aliceId, 'book-shared',
        (t) => t.state == DownloadTaskState.completed);
    await _waitFor(manager, bobId, 'book-shared',
        (t) => t.state == DownloadTaskState.completed);

    // Active profile (Bob) has Bob's target.
    var bobEntry = await activeEntry();
    expect(bobEntry!.downloaded, isTrue);
    expect(bobEntry.folderPath, bobTask.targetDir);

    // Alice's database points to Alice's target.
    await ProfileManager.instance.switchToProfile(
      profileId: aliceId,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    final aliceEntry = await activeEntry();
    expect(aliceEntry!.downloaded, isTrue);
    expect(aliceEntry.folderPath, aliceTask.targetDir);

    final refsFile = File(p.join(tempDir.path, 'shared', '.refs.json'));
    final refs = Map<String, dynamic>.from(
        jsonDecode(await refsFile.readAsString()) as Map);
    expect(
        List<String>.from(refs[p.normalize(aliceTask.targetDir)] as List),
        contains(aliceId));
    expect(
        List<String>.from(refs[p.normalize(bobTask.targetDir)] as List),
        contains(bobId));
  });

  test('sequential downloads by two profiles share one cached folder reference',
      () async {
    final payload = Uint8List.fromList(List<int>.generate(256, (i) => i % 251));
    final manager = newManager(_SimpleAdapter(payload));
    addTearDown(manager.dispose);

    await ProfileManager.instance.switchToProfile(
      profileId: aliceId,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    final aliceTask = await manager.enqueue(
      entryId: 'book-shared',
      title: 'Shared Book',
      url: 'http://jellyfin.local:8096/Items/book-shared/Download',
      headers: const {'Authorization': 'test'},
      profileId: aliceId,
    );
    await _waitFor(manager, aliceId, 'book-shared',
        (t) => t.state == DownloadTaskState.completed);

    await ProfileManager.instance.switchToProfile(
      profileId: bobId,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    final bobTask = await manager.enqueue(
      entryId: 'book-shared',
      title: 'Shared Book',
      url: 'http://jellyfin.local:8096/Items/book-shared/Download',
      headers: const {'Authorization': 'test'},
      profileId: bobId,
    );
    await _waitFor(manager, bobId, 'book-shared',
        (t) => t.state == DownloadTaskState.completed);

    expect(bobTask.targetDir, aliceTask.targetDir);
    final bobEntry = await activeEntry();
    expect(bobEntry!.downloaded, isTrue);
    expect(bobEntry.folderPath, aliceTask.targetDir);

    final refsFile = File(p.join(tempDir.path, 'shared', '.refs.json'));
    final refs = Map<String, dynamic>.from(
        jsonDecode(await refsFile.readAsString()) as Map);
    final refsForFolder =
        List<String>.from(refs[p.normalize(aliceTask.targetDir)] as List);
    expect(refsForFolder, containsAll([aliceId, bobId]));
  });
}
