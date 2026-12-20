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
import 'package:jellybris/services/secure_storage_service.dart';
import 'package:jellybris/services/shared_download_cache.dart';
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
        'accessToken': accessToken,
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

  List<ProfileRecord> get profiles => List.unmodifiable(_profiles);

  String? get activeProfileId => _activeProfileId;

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
    await prefs.setString('accessToken', profile.accessToken);
    final device = prefs.getString('device');
    final deviceId = profile.deviceId.isNotEmpty
        ? profile.deviceId
        : (device ?? 'Jellybris-Desktop');
    await prefs.setString('device', device ?? 'Jellybris');
    await prefs.setString('deviceId', deviceId);
    await prefs.setString('client', 'Jellybris');
    await prefs.setString('version', prefs.getString('version') ?? '2.6.0');
  }

  /// Loads or creates the profile registry and migrates the legacy single
  /// profile database/preferences without data loss.
  Future<ProfileRecord> initialize({
    required String baseDataDir,
    SharedPreferences? prefs,
  }) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();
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
      final profile = ProfileRecord(
        id: id,
        label: preferences.getString('username') ?? 'Perfil principal',
        server: server,
        username: preferences.getString('username') ?? '',
        userId: userId,
        serverId: preferences.getString('ServerId') ?? '',
        libraryPath: libraryPath,
        deviceId: preferences.getString('deviceId') ?? '',
        accessToken: preferences.getString('accessToken') ?? '',
        prefsSnapshot: snapshotScopedPreferences(preferences),
        createdAt: now,
        lastUsedAt: now,
      );
      if (hasLegacySession) {
        await preferences.setString(libraryPathPreference, libraryPath);
      } else {
        await preferences.setString(libraryPathPreference, libraryPath);
      }
      _profiles = [profile];
      _activeProfileId = profile.id;
      if (hasLegacyDb) {
        await _migrateLegacyDatabase(baseDataDir, profile.id);
      }
      await _saveRegistry(preferences);
      await _saveProfileSecureSession(profile, preferences);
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
    // Ensure credentials for the active profile are present (e.g. first launch
    // after upgrading from a build without profile sessions).
    if ((preferences.getString('UserId') ?? '').isEmpty) {
      await _applyCredentialsToPreferences(preferences, active);
    }
    await _saveRegistry(preferences);
    _initialized = true;
    return active;
  }

  Future<void> _saveProfileSecureSession(
    ProfileRecord profile,
    SharedPreferences prefs,
  ) async {
    try {
      await SecureStorageService.saveProfileSession(
        profile.id,
        server: profile.server,
        username: profile.username,
        password: prefs.getString('password') ?? '',
        accessToken: profile.accessToken,
        serverId: profile.serverId,
        userId: profile.userId,
        client: prefs.getString('client') ?? 'Jellybris',
        device: prefs.getString('device') ?? 'Jellybris',
        deviceId: profile.deviceId,
        version: prefs.getString('version') ?? '2.6.0',
      );
    } catch (_) {
      // Secure storage is best-effort; the registry keeps the session fields.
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
      } catch (_) {}
    }
    final isar = await Isar.open(profileSchemas, directory: dir.path);
    try {
      await SharedDownloadCache.instance.migrateProfileDownloads(
        isar,
        profileId: id,
      );
    } catch (e) {
      logger.w('Could not migrate profile downloads to shared cache: $e');
    }
    return isar;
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
    final accessToken = prefs.getString('accessToken') ?? '';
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
    await _saveRegistry(prefs);
    await _saveProfileSecureSession(profile, prefs);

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
      await isar.logins.put(Login(
        serverUrl: server,
        username: username,
        password: password,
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
    // registry in sync across devices/restarts).
    try {
      final session = await SecureStorageService.readProfileSession(target.id);
      if (session.isNotEmpty) {
        if ((session['accessToken'] ?? '').isNotEmpty) {
          target.accessToken = session['accessToken']!;
          await preferences.setString('accessToken', target.accessToken);
        }
        if ((session['username'] ?? '').isNotEmpty) {
          target.username = session['username']!;
          await preferences.setString('username', target.username);
        }
      }
    } catch (_) {}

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
    final profile = _profiles.removeAt(index);
    await _saveRegistry(preferences);
    try {
      await SecureStorageService.deleteProfileSession(profile.id);
    } catch (_) {}
    final dir = Directory(profileDatabaseDirectory(baseDataDir, profile.id));
    if (dir.existsSync()) {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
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
    await prefs.remove('accessToken');
    await prefs.remove('UserId');
    final profile = activeProfile;
    if (profile != null) {
      profile.accessToken = '';
      await _saveRegistry(prefs);
    }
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
