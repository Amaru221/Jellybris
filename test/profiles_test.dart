import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_bootstrap.dart';

Entry _entry(String id, String title) => Entry(
      id: id,
      title: title,
      description: '',
      imagePath: '',
      releaseDate: '',
      path: '$title.epub',
      url: '',
      tags: const [],
      rating: -1,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late String baseDataDir;
  late String libraryRoot;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('jb_profiles_test');
    baseDataDir = Directory('${tempDir.path}/data').path;
    libraryRoot = Directory('${tempDir.path}/docs').path;
    await Directory(baseDataDir).create(recursive: true);
    await Directory(libraryRoot).create(recursive: true);
    profileLibraryRootOverride = libraryRoot;
    ProfileManager.instance.resetForTests();
    final existing = Isar.getInstance();
    if (existing != null) {
      try {
        await existing.close();
      } catch (_) {}
    }
  });

  tearDown(() async {
    profileLibraryRootOverride = null;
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

  test('migrates legacy single-user database and preferences without loss',
      () async {
    final legacyPath = '${tempDir.path}/alice-library';
    await Directory(legacyPath).create(recursive: true);
    SharedPreferences.setMockInitialValues({
      'server': 'http://jellyfin.local:8096',
      'username': 'alice',
      'UserId': 'user-alice',
      'ServerId': 'server-1',
      'accessToken': 'token-alice',
      'libraryPath': legacyPath,
      'theme': 'dark',
      'epubFontScale': 120,
    });

    // Legacy Isar database at the root app data directory.
    final legacyIsar = await Isar.open(
      profileSchemas,
      directory: baseDataDir,
    );
    await legacyIsar.writeTxn(
      () => legacyIsar.entrys.put(_entry('book-a', 'Alice Book')),
    );
    await legacyIsar.close();

    final prefs = await SharedPreferences.getInstance();
    final profile = await ProfileManager.instance.initialize(
      baseDataDir: baseDataDir,
      prefs: prefs,
    );

    expect(profile.username, 'alice');
    expect(profile.userId, 'user-alice');
    expect(profile.libraryPath, legacyPath);
    expect(ProfileManager.instance.profiles, hasLength(1));
    expect(prefs.getString('theme'), 'dark');

    final isar = await ProfileManager.instance.openActiveDatabase(baseDataDir);
    final entries = await isar.entrys.where().findAll();
    expect(entries.map((e) => e.title), ['Alice Book']);
    expect(File('$baseDataDir/default.isar').existsSync(), isFalse);
  });

  test(
      'isolates Isar data, downloads folder, credentials and settings per profile',
      () async {
    final aliceLibrary = '${tempDir.path}/alice-library';
    await Directory(aliceLibrary).create(recursive: true);
    SharedPreferences.setMockInitialValues({
      'server': 'http://jellyfin.local:8096',
      'username': 'alice',
      'UserId': 'user-alice',
      'ServerId': 'server-1',
      'accessToken': 'token-alice',
      'libraryPath': aliceLibrary,
      'theme': 'dark',
      'epubFontScale': 130,
    });
    final prefs = await SharedPreferences.getInstance();
    final alice = await ProfileManager.instance.initialize(
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    var isar = await ProfileManager.instance.openActiveDatabase(baseDataDir);
    await isar.writeTxn(
      () => isar.entrys.put(_entry('book-a', 'Alice Book')),
    );

    // Login as Bob: new profile with separate DB/preferences/library folder.
    await prefs.setString('server', 'http://jellyfin.local:8096');
    await prefs.setString('username', 'bob');
    await prefs.setString('UserId', 'user-bob');
    await prefs.setString('ServerId', 'server-1');
    await prefs.setString('accessToken', 'token-bob');
    await prefs.setString('theme', 'light');
    final bob = await ProfileManager.instance.onLoginSuccess(
      prefs: prefs,
      baseDataDir: baseDataDir,
      password: 'bob-secret',
      device: 'Test PC',
    );
    expect(bob.id, isNot(alice.id));
    expect(bob.libraryPath, isNot(alice.libraryPath));
    expect(prefs.getString('theme'), isNot('dark'));
    expect(prefs.getString('UserId'), 'user-bob');
    // Tokens are never written to SharedPreferences (E10-T3).
    expect(prefs.getString('accessToken'), isNull);
    expect(SessionStore.accessToken, 'token-bob');
    expect(ProfileManager.instance.profiles, hasLength(2));
    await prefs.setString('theme', 'light');

    isar = Isar.getInstance()!;
    expect(await isar.entrys.where().findAll(), isEmpty);
    await isar.writeTxn(
      () => isar.entrys.put(_entry('book-b', 'Bob Book')),
    );

    // Switch back to Alice without a password: her data and settings return.
    await ProfileManager.instance.switchToProfile(
      profileId: alice.id,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    expect(prefs.getString('theme'), 'dark');
    expect(prefs.get('epubFontScale'), 130);
    expect(prefs.getString('UserId'), 'user-alice');
    expect(prefs.getString('accessToken'), isNull);
    expect(SessionStore.accessToken, 'token-alice');
    expect(prefs.getString('libraryPath'), aliceLibrary);
    isar = Isar.getInstance()!;
    var entries = await isar.entrys.where().findAll();
    expect(entries.map((e) => e.title), ['Alice Book']);

    // Switch to Bob again: only Bob's library is visible.
    await ProfileManager.instance.switchToProfile(
      profileId: bob.id,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    expect(prefs.getString('theme'), 'light');
    expect(prefs.getString('UserId'), 'user-bob');
    isar = Isar.getInstance()!;
    entries = await isar.entrys.where().findAll();
    expect(entries.map((e) => e.title), ['Bob Book']);

    // Removing an inactive profile deletes its registry entry and local DB.
    await ProfileManager.instance.removeProfile(
      profileId: alice.id,
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    expect(ProfileManager.instance.profiles.map((p) => p.id), [bob.id]);
    expect(
      Directory(profileDatabaseDirectory(baseDataDir, alice.id)).existsSync(),
      isFalse,
    );
  });

  test('sign out clears only the active profile session', () async {
    SharedPreferences.setMockInitialValues({
      'server': 'http://jellyfin.local:8096',
      'username': 'alice',
      'UserId': 'user-alice',
      'ServerId': 'server-1',
      'accessToken': 'token-alice',
      'libraryPath': '${tempDir.path}/alice-library',
    });
    await Directory('${tempDir.path}/alice-library').create(recursive: true);
    final prefs = await SharedPreferences.getInstance();
    await ProfileManager.instance.initialize(
      baseDataDir: baseDataDir,
      prefs: prefs,
    );
    await ProfileManager.instance.openActiveDatabase(baseDataDir);
    await ProfileManager.instance.signOutActive(prefs);
    expect(prefs.getString('accessToken'), isNull);
    expect(prefs.getString('UserId'), isNull);
    expect(SessionStore.accessToken, isEmpty);
    expect(SessionStore.password, isEmpty);
    expect(ProfileManager.instance.profiles, hasLength(1));
    expect(ProfileManager.instance.activeProfile!.accessToken, isEmpty);
  });
}
