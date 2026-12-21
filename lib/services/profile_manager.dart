// Multi-profile manager: separates local Isar data, downloaded library folder
// and user preferences per Jellyfin account on the same device.
//
// Layout on disk:
//   <appData>/profiles/<profileId>/            Isar database for the profile
//   <Documents>/Jellybris/profiles/<profileId>/ default downloads (new profiles)
//
// The legacy single-user database (`<appData>/default.isar`) and preferences
// are migrated without losing data into the first profile.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/annotation_conflict.dart';
import 'package:jellybris/models/achievement_local.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/favorite_local.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/models/login.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/models/study_card.dart';
import 'package:jellybris/services/achievement_controller.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/secure_storage_service.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:jellybris/services/tls_policy.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/variables.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

const String profileRegistryKey = 'jellybris.profiles.registry';
const String activeProfileIdKey = 'jellybris.profiles.active';
const String defaultProfileId = 'default';

const Set<String> _globalPreferenceKeys = {
  profileRegistryKey,
  activeProfileIdKey,
  'useSentry',
  'updateCacheJson',
  'updateLastCheck',
  'updateSkippedVersion',
  'updateNotifyOnStartup',
  'allowSelfSignedServerCertificate',
};

const Set<String> profileCredentialKeys = {
  'server',
  'accessToken',
  'UserId',
  'ServerId',
  'username',
  'password',
  'client',
  'device',
  'deviceId',
  'version',
  'comicsId',
  'comicsIds',
  'categories',
};

bool isProfileScopedPreference(String key) =>
    !_globalPreferenceKeys.contains(key) &&
    !key.startsWith('jellybris.profiles.') &&
    !profileCredentialKeys.contains(key);

final List<CollectionSchema<dynamic>> profileSchemas = [
  EntrySchema,
  FolderSchema,
  LoginSchema,
  BookAnnotationSchema,
  AnnotationConflictSchema,
  ReadingProgressLocalSchema,
  ClientDataBlobLocalSchema,
  FavoriteLocalSchema,
  StudyCardSchema,
  StudyReviewLogSchema,
  AchievementRecordSchema,
  ReadingSessionLocalSchema,
  ReadingDailyStatsSchema,
  BookReadingHistorySchema,
  AchievementCounterSchema,
];

class ProfileRecord {
  final String id;
  String label;
  String server;
  String username;
  String userId;
  String serverId;
  String libraryPath;
  String deviceId;
  String accessToken;
  Map<String, dynamic> prefsSnapshot;
  DateTime createdAt;
  DateTime lastUsedAt;

  ProfileRecord({
    required this.id,
    required this.label,
    required this.server,
    required this.username,
    required this.userId,
    this.serverId = '',
    required this.libraryPath,
    this.deviceId = '',
    this.accessToken = '',
    Map<String, dynamic>? prefsSnapshot,
    required this.createdAt,
    required this.lastUsedAt,
  }) : prefsSnapshot = prefsSnapshot ?? <String, dynamic>{};

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'label': label,
        'server': server,
        'username': username,
        'userId': userId,
        'serverId': serverId,
        'libraryPath': libraryPath,
        'deviceId': deviceId,
        // accessToken is intentionally NOT serialized here (E10-T3); it is
        // stored only in the platform secure store.
        'prefsSnapshot': prefsSnapshot,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'lastUsedAt': lastUsedAt.toUtc().toIso8601String(),
      };

  factory ProfileRecord.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    final rawSnapshot = json['prefsSnapshot'];
    return ProfileRecord(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      server: (json['server'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      serverId: (json['serverId'] ?? '').toString(),
      libraryPath: (json['libraryPath'] ?? '').toString(),
      deviceId: (json['deviceId'] ?? '').toString(),
      accessToken: (json['accessToken'] ?? '').toString(),
      prefsSnapshot: rawSnapshot is Map
          ? rawSnapshot.map((key, value) => MapEntry(key.toString(), value))
          : <String, dynamic>{},
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? now,
      lastUsedAt:
          DateTime.tryParse((json['lastUsedAt'] ?? '').toString()) ?? now,
    );
  }

  String get displayName => label.trim().isNotEmpty
      ? label.trim()
      : (username.trim().isNotEmpty ? username.trim() : server);
}

String profileIdFor(String server, String userId) {
  final digest = sha1.convert(utf8.encode('$server|$userId')).toString();
  return 'p_${digest.substring(0, 16)}';
}

String profileDatabaseDirectory(String baseDataDir, String profileId) =>
    p.join(baseDataDir, 'profiles', profileId);

/// Test override to avoid platform channels when resolving Documents/Jellybris.
String? profileLibraryRootOverride;

Future<String> profileDefaultLibraryPath(String profileId) async {
  final base = profileLibraryRootOverride ?? await getDefaultLibraryDirectory();
  return p.join(base, 'profiles', profileId);
}

class ProfileManager {
  ProfileManager._();

  static final ProfileManager instance = ProfileManager._();

  List<ProfileRecord> _profiles = [];
  String? _activeProfileId;
  bool _initialized = false;
  String? _baseDataDir;

  List<ProfileRecord> get profiles => List.unmodifiable(_profiles);

  String? get activeProfileId => _activeProfileId;

  String? get baseDataDir => _baseDataDir;

  ProfileRecord? get activeProfile {
    final id = _activeProfileId;
    if (id == null) return null;
    for (final profile in _profiles) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  /// Test helper to reset in-memory state between runs.
  void resetForTests() {
    _profiles = [];
    _activeProfileId = null;
    _initialized = false;
    _baseDataDir = null;
  }

  Future<void> _loadRegistry(SharedPreferences prefs) async {
    final raw = prefs.getString(profileRegistryKey);
    _profiles = [];
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              final record =
                  ProfileRecord.fromJson(item.cast<String, dynamic>());
              if (record.id.isNotEmpty) _profiles.add(record);
            }
          }
        }
      } catch (e) {
        logger.w('Could not parse profile registry: $e');
      }
    }
    final active = prefs.getString(activeProfileIdKey);
    if (active != null && _profiles.any((profile) => profile.id == active)) {
      _activeProfileId = active;
    } else if (_profiles.isNotEmpty) {
      _activeProfileId = _profiles.first.id;
    } else {
      _activeProfileId = null;
    }
  }

  Future<void> _saveRegistry(SharedPreferences prefs) async {
    final raw =
        jsonEncode(_profiles.map((profile) => profile.toJson()).toList());
    await prefs.setString(profileRegistryKey, raw);
    final active = _activeProfileId;
    if (active != null) {
      await prefs.setString(activeProfileIdKey, active);
    } else {
      await prefs.remove(activeProfileIdKey);
    }
  }

  Map<String, dynamic> snapshotScopedPreferences(SharedPreferences prefs) {
    final snapshot = <String, dynamic>{};
    for (final key in prefs.getKeys()) {
      if (!isProfileScopedPreference(key)) continue;
      final value = prefs.get(key);
      if (value == null) continue;
      snapshot[key] = _encodePrefValue(value);
    }
    return snapshot;
  }

  dynamic _encodePrefValue(Object value) {
    if (value is List) return value.map((e) => e.toString()).toList();
    return value;
  }

  Future<void> _applySnapshotToPreferences(
    SharedPreferences prefs,
    Map<String, dynamic> snapshot,
  ) async {
    final toRemove = prefs
        .getKeys()
        .where(isProfileScopedPreference)
        .toList(growable: false);
    for (final key in toRemove) {
      await prefs.remove(key);
    }
    for (final entry in snapshot.entries) {
      if (!isProfileScopedPreference(entry.key)) continue;
      final value = entry.value;
      if (value is String) {
        await prefs.setString(entry.key, value);
      } else if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is double) {
        await prefs.setDouble(entry.key, value);
      } else if (value is List) {
        await prefs.setStringList(
          entry.key,
          value.map((e) => e.toString()).toList(),
        );
      }
    }
  }

  Future<void> _applyCredentialsToPreferences(
    SharedPreferences prefs,
    ProfileRecord profile,
  ) async {
    await prefs.setString('server', profile.server);
    await prefs.setString('username', profile.username);
    await prefs.setString('UserId', profile.userId);
    await prefs.setString('ServerId', profile.serverId);
    // Token lives in memory/secure store, never in SharedPreferences.
    await prefs.remove('accessToken');
    if (profile.accessToken.isNotEmpty) {
      SessionStore.setAccessToken(profile.accessToken);
    }
    final device = prefs.getString('device');
    final deviceId = profile.deviceId.isNotEmpty
        ? profile.deviceId
        : (device ?? 'Jellybris-Desktop');
    await prefs.setString('device', device ?? 'Jellybris');
    await prefs.setString('deviceId', deviceId);
    await prefs.setString('client', 'Jellybris');
    await prefs.setString('version', prefs.getString('version') ?? '2.6.0');
    TlsPolicy.configure(
      serverUrl: profile.server,
      allowSelfSigned: prefs.getBool(
              allowSelfSignedServerCertificatePreference) ??
          false,
    );
  }

  /// Loads or creates the profile registry and migrates the legacy single
  /// profile database/preferences without data loss.
  Future<ProfileRecord> initialize({
    required String baseDataDir,
    SharedPreferences? prefs,
  }) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();
    _baseDataDir = baseDataDir;
    await _loadRegistry(preferences);
    final now = DateTime.now().toUtc();

    if (_profiles.isEmpty) {
      final hasLegacySession =
          (preferences.getString('server') ?? '').isNotEmpty ||
              (preferences.getString('UserId') ?? '').isNotEmpty ||
              (preferences.getString('username') ?? '').isNotEmpty;
      final server = preferences.getString('server') ?? '';
      final userId = preferences.getString('UserId') ?? '';
      final id = hasLegacySession
          ? profileIdFor(server, userId.isEmpty ? 'legacy' : userId)
          : defaultProfileId;
      var libraryPath = preferences.getString(libraryPathPreference) ?? '';
      if (libraryPath.trim().isEmpty) {
        libraryPath = hasLegacySession
            ? await getDefaultLibraryDirectory()
            : await profileDefaultLibraryPath(id);
      }
      await Directory(libraryPath).create(recursive: true);
      final hasLegacyDb =
          File(p.join(baseDataDir, 'default.isar')).existsSync();
      final legacyToken = (preferences.getString('accessToken') ?? '').trim();
      final profile = ProfileRecord(
        id: id,
        label: preferences.getString('username') ?? 'Perfil principal',
        server: server,
        username: preferences.getString('username') ?? '',
        userId: userId,
        serverId: preferences.getString('ServerId') ?? '',
        libraryPath: libraryPath,
        deviceId: preferences.getString('deviceId') ?? '',
        accessToken: legacyToken,
        prefsSnapshot: snapshotScopedPreferences(preferences),
        createdAt: now,
        lastUsedAt: now,
      );
      if (legacyToken.isNotEmpty) {
        SessionStore.setAccessToken(legacyToken);
      }
      await preferences.remove('accessToken');
      await preferences.remove('password');
      await preferences.setString(libraryPathPreference, libraryPath);
      _profiles = [profile];
      _activeProfileId = profile.id;
      if (hasLegacyDb) {
        await _migrateLegacyDatabase(baseDataDir, profile.id);
      }
      await _saveRegistry(preferences);
      await _saveProfileSecureSession(profile, preferences);
      TlsPolicy.configure(
        serverUrl: profile.server,
        allowSelfSigned: preferences.getBool(
                allowSelfSignedServerCertificatePreference) ??
            false,
      );
      _initialized = true;
      return profile;
    }

    final active = activeProfile ?? _profiles.first;
    _activeProfileId = active.id;
    if (active.libraryPath.trim().isEmpty) {
      active.libraryPath = await profileDefaultLibraryPath(active.id);
      await Directory(active.libraryPath).create(recursive: true);
    }
    if ((preferences.getString(libraryPathPreference) ?? '').isEmpty) {
      await preferences.setString(libraryPathPreference, active.libraryPath);
    }
    // Restore the active profile's token from the secure store (never from
    // the registry JSON) and migrate legacy plaintext tokens if present.
    if (active.accessToken.isEmpty) {
      try {
        final session =
            await SecureStorageService.readProfileSession(active.id);
        if ((session['accessToken'] ?? '').isNotEmpty) {
          active.accessToken = session['accessToken']!;
        }
        if ((session['password'] ?? '').isNotEmpty) {
          SessionStore.setPassword(session['password']!);
        }
      } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }
    } else {
      await _saveProfileSecureSession(active, preferences);
    }
    if (active.accessToken.isNotEmpty) {
      SessionStore.setAccessToken(active.accessToken);
    }
    final legacyPrefsToken = preferences.getString('accessToken');
    if (legacyPrefsToken != null) {
      if (active.accessToken.isEmpty && legacyPrefsToken.trim().isNotEmpty) {
        active.accessToken = legacyPrefsToken.trim();
        SessionStore.setAccessToken(active.accessToken);
        await _saveProfileSecureSession(active, preferences);
      }
      await preferences.remove('accessToken');
    }
    await preferences.remove('password');
    // Ensure credentials for the active profile are present (e.g. first launch
    // after upgrading from a build without profile sessions).
    if ((preferences.getString('UserId') ?? '').isEmpty) {
      await _applyCredentialsToPreferences(preferences, active);
    }
    TlsPolicy.configure(
      serverUrl: preferences.getString('server') ?? active.server,
      allowSelfSigned: preferences.getBool(
              allowSelfSignedServerCertificatePreference) ??
          false,
    );
    await _saveRegistry(preferences);
    _initialized = true;
    return active;
  }

  Future<void> _saveProfileSecureSession(
    ProfileRecord profile,
    SharedPreferences prefs, {
    String? password,
  }) async {
    try {
      var effectivePassword = password ?? SessionStore.password;
      if (effectivePassword.isEmpty) {
        try {
          final existing =
              await SecureStorageService.readProfileSession(profile.id);
          effectivePassword = existing['password'] ?? '';
        } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }
      }
      await SessionStore.saveProfileSession(
        profileId: profile.id,
        server: profile.server,
        username: profile.username,
        password: effectivePassword,
        accessToken: profile.accessToken,
        serverId: profile.serverId,
        userId: profile.userId,
        client: prefs.getString('client') ?? 'Jellybris',
        device: prefs.getString('device') ?? 'Jellybris',
        deviceId: profile.deviceId,
        version: prefs.getString('version') ?? '2.6.0',
      );
    } catch (_) {
      // Secure storage is best-effort; the in-memory session keeps working.
    }
  }

  Future<void> _migrateLegacyDatabase(
    String baseDataDir,
    String profileId,
  ) async {
    final targetDir =
        Directory(profileDatabaseDirectory(baseDataDir, profileId));
    await targetDir.create(recursive: true);
    if (File(p.join(targetDir.path, 'default.isar')).existsSync()) return;
    final legacy = Directory(baseDataDir);
    if (!legacy.existsSync()) return;
    await for (final entity in legacy.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!name.startsWith('default.isar')) continue;
      try {
        await entity.rename(p.join(targetDir.path, name));
      } catch (e) {
        logger.w('Could not migrate legacy database file $name: $e');
      }
    }
  }

  /// Opens the active profile database (used by main at startup and switches).
  Future<Isar> openActiveDatabase(String baseDataDir) async {
    _baseDataDir = baseDataDir;
    final id = _activeProfileId ?? defaultProfileId;
    if (_activeProfileId == null) {
      _activeProfileId = id;
    }
    final dir = Directory(profileDatabaseDirectory(baseDataDir, id));
    await dir.create(recursive: true);
    final existing = Isar.getInstance();
    if (existing != null) {
      try {
        await existing.close();
      } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }
    }
    final isar = await Isar.open(profileSchemas, directory: dir.path);
    try {
      await _applyPendingDownloadCompletions(isar, id);
      await SharedDownloadCache.instance.migrateProfileDownloads(
        isar,
        profileId: id,
      );
      await SharedDownloadCache.instance.repairDownloadedEntries(
        isar,
        profileId: id,
      );
    } catch (e) {
      logger.w('Could not migrate profile downloads to shared cache: $e');
    }
    return isar;
  }

  /// Runs [action] against the Isar database that belongs to [profileId].
  ///
  /// Isar only allows one open instance per name, so a background download can
  /// only write directly when its owner profile is the active one. For any
  /// other profile the completion is journaled by [queueDownloadCompletion]
  /// and applied when that profile is opened (E10-T4).
  Future<void> runInProfileDatabase(
    String profileId,
    Future<void> Function(Isar isar) action,
  ) async {
    final activeIsar = Isar.getInstance();
    if (_activeProfileId == profileId && activeIsar != null) {
      await action(activeIsar);
      return;
    }
    if (_baseDataDir == null &&
        activeIsar != null &&
        (_activeProfileId == profileId || _activeProfileId == null)) {
      await action(activeIsar);
    }
  }

  File _pendingDownloadsFile(String baseDataDir, String profileId) => File(
        p.join(
          profileDatabaseDirectory(baseDataDir, profileId),
          'pending_downloads.json',
        ),
      );

  Future<void> _pendingWriteChain = Future<void>.value();

  /// Journals a completed download for [profileId] so it is applied to that
  /// profile's Isar database even if another profile is active right now.
  Future<void> queueDownloadCompletion({
    required String profileId,
    required String entryId,
    required String folderPath,
    required String filePath,
  }) async {
    final pid = profileId.trim();
    if (pid.isEmpty || entryId.isEmpty) return;
    final activeIsar = Isar.getInstance();
    if (_activeProfileId == pid && activeIsar != null) {
      await _applyDownloadCompletion(
        activeIsar,
        entryId: entryId,
        folderPath: folderPath,
        filePath: filePath,
      );
      try {
        await AchievementService.instance.onDownloadCompleted();
      } catch (_) {}
      return;
    }
    final base = _baseDataDir;
    if (base == null) return;
    if (_profiles.isNotEmpty && !_profiles.any((p) => p.id == pid)) return;
    _pendingWriteChain = _pendingWriteChain.then((_) async {
      try {
        final file = _pendingDownloadsFile(base, pid);
        await file.parent.create(recursive: true);
        Map<String, dynamic> pending = <String, dynamic>{};
        if (await file.exists()) {
          try {
            final decoded = jsonDecode(await file.readAsString());
            if (decoded is Map) {
              pending = Map<String, dynamic>.from(decoded);
            }
          } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }
        }
        pending[entryId] = <String, String>{
          'folderPath': folderPath,
          'filePath': filePath,
        };
        await file.writeAsString(jsonEncode(pending), flush: true);
      } catch (e) {
        logger.w('Could not journal download completion for $pid: $e');
      }
    });
    await _pendingWriteChain;
  }

  Future<void> _applyDownloadCompletion(
    Isar isar, {
    required String entryId,
    required String folderPath,
    required String filePath,
  }) async {
    try {
      final entry =
          await isar.entrys.where().idEqualTo(entryId).findFirst();
      if (entry == null) return;
      entry.downloaded = true;
      // Preserve progress/pageNum acquired before or while downloading.
      entry.folderPath = folderPath;
      entry.filePath = filePath;
      await isar.writeTxn(() async {
        await isar.entrys.put(entry);
      });
    } catch (e) {
      logger.w('Could not apply download completion for $entryId: $e');
    }
  }

  Future<void> _applyPendingDownloadCompletions(
    Isar isar,
    String profileId,
  ) async {
    final base = _baseDataDir;
    if (base == null) return;
    final file = _pendingDownloadsFile(base, profileId);
    try {
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) {
        await file.delete();
        return;
      }
      for (final item in decoded.entries) {
        final entryId = item.key.toString();
        final value = item.value;
        if (value is! Map) continue;
        await _applyDownloadCompletion(
          isar,
          entryId: entryId,
          folderPath: (value['folderPath'] ?? '').toString(),
          filePath: (value['filePath'] ?? '').toString(),
        );
      }
      await file.delete();
    } catch (e) {
      logger.w('Could not apply pending download completions for $profileId: $e');
    }
  }

  /// Called after a successful Jellyfin login. Creates or activates the
  /// matching profile, isolates its Isar database/preferences/download folder
  /// and stores the login entry inside that profile's database.
  Future<ProfileRecord> onLoginSuccess({
    required SharedPreferences prefs,
    required String baseDataDir,
    required String password,
    required String device,
  }) async {
    if (!_initialized) await _loadRegistry(prefs);
    final server = normalizeServerUrl(prefs.getString('server') ?? '');
    final username = prefs.getString('username') ?? '';
    final userId = prefs.getString('UserId') ?? '';
    final serverId = prefs.getString('ServerId') ?? '';
    final legacyPrefToken = (prefs.getString('accessToken') ?? '').trim();
    final accessToken = legacyPrefToken.isNotEmpty
        ? legacyPrefToken
        : SessionStore.accessToken;
    final id = profileIdFor(server, userId.isEmpty ? username : userId);
    final now = DateTime.now().toUtc();
    var profile = _profiles.where((p) => p.id == id).firstOrNull;
    final previousActiveId = _activeProfileId;

    if (profile == null) {
      final libraryPath = await profileDefaultLibraryPath(id);
      await Directory(libraryPath).create(recursive: true);
      profile = ProfileRecord(
        id: id,
        label: username,
        server: server,
        username: username,
        userId: userId,
        serverId: serverId,
        libraryPath: libraryPath,
        deviceId: prefs.getString('deviceId') ?? '',
        accessToken: accessToken,
        prefsSnapshot: previousActiveId == null ? {} : <String, dynamic>{},
        createdAt: now,
        lastUsedAt: now,
      );
      _profiles.add(profile);
      await _applySnapshotToPreferences(prefs, {});
      await prefs.setString(libraryPathPreference, libraryPath);
    } else {
      // Restore this profile's saved preferences if we are switching from
      // another active profile, then update its session metadata.
      if (previousActiveId != null && previousActiveId != id) {
        final previous = _profiles
            .where((candidate) => candidate.id == previousActiveId)
            .firstOrNull;
        if (previous != null) {
          previous.prefsSnapshot = snapshotScopedPreferences(prefs);
          previous.lastUsedAt = now;
        }
        await _applySnapshotToPreferences(prefs, profile.prefsSnapshot);
        await prefs.setString(libraryPathPreference, profile.libraryPath);
      }
      profile
        ..label = profile.label.trim().isEmpty ? username : profile.label
        ..server = server
        ..username = username
        ..userId = userId
        ..serverId = serverId
        ..deviceId = prefs.getString('deviceId') ?? profile.deviceId
        ..accessToken = accessToken
        ..lastUsedAt = now;
      if (profile.prefsSnapshot.isEmpty) {
        profile.prefsSnapshot = snapshotScopedPreferences(prefs);
      }
    }

    // Capture any fresh scoped preferences for the profile being activated.
    if (previousActiveId == id) {
      profile.prefsSnapshot = snapshotScopedPreferences(prefs);
    }
    _activeProfileId = id;
    await _applyCredentialsToPreferences(prefs, profile);
    await prefs.setString(libraryPathPreference, profile.libraryPath);
    await prefs.setString('device', device);
    await prefs.remove('accessToken');
    await prefs.remove('password');
    await _saveRegistry(prefs);
    await _saveProfileSecureSession(profile, prefs, password: password);

    final isar = await openActiveDatabase(baseDataDir);
    try {
      await AchievementController.instance
          .initialize(isar: isar, prefs: prefs);
    } catch (_) {}
    await isar.writeTxn(() async {
      final previous = await isar.logins.where().findAll();
      if (previous.isNotEmpty) {
        await isar.logins.deleteAll(previous.map((e) => e.isarId).toList());
      }
      // The password is stored only in the platform secure store (E10-T3).
      await isar.logins.put(Login(
        serverUrl: server,
        username: username,
        password: '',
      ));
    });
    localPath = await resolveLibraryDirectory();
    return profile;
  }

  /// Switches to another saved profile without requiring a new login.
  Future<ProfileRecord> switchToProfile({
    required String profileId,
    required String baseDataDir,
    SharedPreferences? prefs,
  }) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();
    if (!_initialized) await _loadRegistry(preferences);
    final target = _profiles.where((p) => p.id == profileId).firstOrNull;
    if (target == null) {
      throw StateError('Profile not found: $profileId');
    }
    final previousActiveId = _activeProfileId;
    if (previousActiveId == profileId) return target;
    final now = DateTime.now().toUtc();
    if (previousActiveId != null) {
      final previous = _profiles
          .where((candidate) => candidate.id == previousActiveId)
          .firstOrNull;
      if (previous != null) {
        previous.prefsSnapshot = snapshotScopedPreferences(preferences);
        previous.lastUsedAt = now;
      }
    }
    await _applySnapshotToPreferences(preferences, target.prefsSnapshot);
    if (target.libraryPath.trim().isEmpty) {
      target.libraryPath = await profileDefaultLibraryPath(target.id);
      await Directory(target.libraryPath).create(recursive: true);
    }
    await preferences.setString(libraryPathPreference, target.libraryPath);
    await _applyCredentialsToPreferences(preferences, target);
    target.lastUsedAt = now;
    _activeProfileId = target.id;
    await _saveRegistry(preferences);

    // Restore secure-storage session when available (keeps secure store and
    // in-memory session in sync across restarts). Never restore the token from
    // SharedPreferences or the registry JSON.
    try {
      final session = await SecureStorageService.readProfileSession(target.id);
      if (session.isNotEmpty) {
        if ((session['accessToken'] ?? '').isNotEmpty) {
          target.accessToken = session['accessToken']!;
        }
        if ((session['password'] ?? '').isNotEmpty) {
          SessionStore.setPassword(session['password']!);
        }
        if ((session['username'] ?? '').isNotEmpty) {
          target.username = session['username']!;
          await preferences.setString('username', target.username);
        }
      }
    } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }
    if (target.accessToken.isNotEmpty) {
      SessionStore.setAccessToken(target.accessToken);
    } else {
      SessionStore.setAccessToken('');
    }
    await preferences.remove('accessToken');
    await preferences.remove('password');
    TlsPolicy.configure(
      serverUrl: target.server,
      allowSelfSigned: preferences.getBool(
              allowSelfSignedServerCertificatePreference) ??
          false,
    );

    final isar = await openActiveDatabase(baseDataDir);
    try {
      await AchievementController.instance
          .initialize(isar: isar, prefs: preferences);
    } catch (_) {}
    localPath = await resolveLibraryDirectory();
    return target;
  }

  Future<void> removeProfile({
    required String profileId,
    required String baseDataDir,
    SharedPreferences? prefs,
  }) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();
    if (!_initialized) await _loadRegistry(preferences);
    if (profileId == _activeProfileId) {
      throw StateError('Cannot remove the active profile.');
    }
    final index = _profiles.indexWhere((profile) => profile.id == profileId);
    if (index < 0) return;
    final profile = _profiles[index];

    // Collect the profile's downloaded folders (and pending completions)
    // before deleting its database, then release its shared-cache references
    // without touching files still referenced by other profiles (E10-T6).
    final downloadedPaths = await _readProfileDownloadedPaths(
      baseDataDir,
      profileId,
    );

    _profiles.removeAt(index);
    await _saveRegistry(preferences);
    try {
      await SecureStorageService.deleteProfileSession(profile.id);
    } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }
    for (final item in downloadedPaths) {
      try {
        await SharedDownloadCache.instance.release(
          item.$1,
          profileId: profileId,
          extraFiles: item.$2.isEmpty ? const [] : [item.$2],
        );
      } catch (e) {
        logger.w('Could not release shared download for $profileId: $e');
      }
    }
    final dir = Directory(profileDatabaseDirectory(baseDataDir, profile.id));
    if (dir.existsSync()) {
      try {
        await dir.delete(recursive: true);
      } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }
    }
  }

  Future<List<(String, String)>> _readProfileDownloadedPaths(
    String baseDataDir,
    String profileId,
  ) async {
    final paths = <(String, String)>[];
    final profileDir = profileDatabaseDirectory(baseDataDir, profileId);
    // Pending completions journaled while another profile was active.
    try {
      final pendingFile =
          _pendingDownloadsFile(baseDataDir, profileId);
      if (await pendingFile.exists()) {
        final decoded = jsonDecode(await pendingFile.readAsString());
        if (decoded is Map) {
          for (final value in decoded.values) {
            if (value is Map) {
              final folder = (value['folderPath'] ?? '').toString();
              final file = (value['filePath'] ?? '').toString();
              if (folder.trim().isNotEmpty) paths.add((folder, file));
            }
          }
        }
      }
    } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }

    // Copy the inactive profile DB to a temporary named instance so we can
    // read its entries without disturbing the active Isar singleton.
    final source = File(p.join(profileDir, 'default.isar'));
    if (!await source.exists()) return paths;
    Directory? tmpDir;
    Isar? isar;
    try {
      tmpDir = await Directory.systemTemp.createTemp('jb_profile_remove');
      final name = 'remove_${DateTime.now().microsecondsSinceEpoch}';
      await source.copy(p.join(tmpDir.path, '$name.isar'));
      isar = await Isar.open(
        profileSchemas,
        directory: tmpDir.path,
        name: name,
      );
      final entries = await isar.entrys
          .where()
          .filter()
          .downloadedEqualTo(true)
          .findAll();
      for (final entry in entries) {
        if (entry.folderPath.trim().isNotEmpty) {
          paths.add((entry.folderPath, entry.filePath));
        }
      }
    } catch (e) {
      logger.w('Could not inspect downloads of profile $profileId: $e');
    } finally {
      try {
        await isar?.close();
      } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }
      try {
        if (tmpDir != null && await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      } catch (e) { logger.w('Swallowed error in profile_manager.dart: $e'); }
    }
    return paths;
  }

  Future<void> renameProfile({
    required String profileId,
    required String label,
    SharedPreferences? prefs,
  }) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();
    if (!_initialized) await _loadRegistry(preferences);
    final profile = _profiles.where((p) => p.id == profileId).firstOrNull;
    if (profile == null) return;
    profile.label = label.trim().isEmpty ? profile.username : label.trim();
    await _saveRegistry(preferences);
  }

  Future<void> signOutActive(SharedPreferences prefs) async {
    final profile = activeProfile;
    await SessionStore.clearSecureSession(profileId: profile?.id);
    for (final key in const [
      'accessToken',
      'password',
      'UserId',
      'ServerId',
      'server',
      'username',
    ]) {
      await prefs.remove(key);
    }
    if (profile != null) {
      profile.accessToken = '';
      await _saveRegistry(prefs);
    }
    TlsPolicy.clear();
    final isar = Isar.getInstance();
    if (isar != null) {
      final logins = await isar.logins.where().findAll();
      await isar.writeTxn(() async {
        await isar.logins.deleteAll(logins.map((e) => e.isarId).toList());
      });
    }
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    if (!iterator.moveNext()) return null;
    return iterator.current;
  }
}
