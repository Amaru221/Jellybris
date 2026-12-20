// App-wide update state: checks GitHub Releases for new versions and drives
// the download/install flow from both the startup notice and Settings.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:jellybris/services/update_installer.dart';
import 'package:jellybris/services/update_service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:jellybris/variables.dart';

enum UpdatePhase { idle, checking, upToDate, available, downloading, error }

class UpdateChangeNotifier extends ChangeNotifier {
  UpdateChangeNotifier({
    required this.service,
    required this.installer,
    required this.prefs,
    String? currentVersionOverride,
  }) : _currentVersionOverride = currentVersionOverride;

  static const String _kSkippedVersion = 'updateSkippedVersion';
  static const String _kNotifyOnStartup = 'updateNotifyOnStartup';
  static const String _kCacheJson = 'updateCacheJson';
  static const String _kCacheTime = 'updateCacheTime';
  static const Duration _cacheTtl = Duration(minutes: 30);

  final UpdateService service;
  final UpdateInstaller installer;
  final SharedPreferences prefs;
  final String? _currentVersionOverride;

  UpdatePhase _phase = UpdatePhase.idle;
  AppRelease? _latestRelease;
  String _currentVersion = '';
  String _buildNumber = '';
  String? _error;
  String? _statusMessage;
  double _downloadProgress = 0;
  int _downloadedBytes = 0;
  int _totalBytes = 0;
  DateTime? _lastChecked;
  bool _startupPromptShown = false;

  UpdatePhase get phase => _phase;
  AppRelease? get latestRelease => _latestRelease;
  String get currentVersion => _currentVersion;
  String get buildNumber => _buildNumber;
  String get currentDisplayVersion =>
      _buildNumber.isEmpty ? _currentVersion : '$_currentVersion+$_buildNumber';
  String? get error => _error;
  String? get statusMessage => _statusMessage;
  double get downloadProgress => _downloadProgress;
  int get downloadedBytes => _downloadedBytes;
  int get totalBytes => _totalBytes;
  DateTime? get lastChecked => _lastChecked;

  bool get hasUpdate =>
      _latestRelease != null &&
      isNewerVersion(_latestRelease!.version, _currentVersion);

  bool get canAutoInstall =>
      _latestRelease != null && installer.canAutoInstall(_latestRelease!);

  String? get assetName {
    final release = _latestRelease;
    if (release == null) return null;
    return installer.assetFor(release)?.name;
  }

  bool get isChecking => _phase == UpdatePhase.checking;
  bool get isDownloading => _phase == UpdatePhase.downloading;

  bool get notifyOnStartup => prefs.getBool(_kNotifyOnStartup) ?? true;

  set notifyOnStartup(bool value) {
    prefs.setBool(_kNotifyOnStartup, value);
    notifyListeners();
  }

  String get skippedVersion => prefs.getString(_kSkippedVersion) ?? '';

  Future<void> loadCurrentVersion() async {
    if (_currentVersion.isNotEmpty) return;
    final override = _currentVersionOverride;
    if (override != null) {
      _currentVersion = override;
      return;
    }
    try {
      final info = await PackageInfo.fromPlatform();
      _currentVersion = info.version;
      _buildNumber = info.buildNumber;
    } catch (e) {
      logger.w('Could not read package info for update checks: $e');
    }
  }

  /// Returns true when a newer release is available. Non-manual checks reuse
  /// the cached GitHub response for up to 30 minutes to respect the GitHub
  /// API rate limit; manual checks always hit the network.
  Future<bool> check({bool manual = false}) async {
    if (_phase == UpdatePhase.checking || _phase == UpdatePhase.downloading) {
      return hasUpdate;
    }
    await loadCurrentVersion();

    if (!manual) {
      final cached = _readCache();
      if (cached != null) {
        _applyRelease(cached.release);
        return hasUpdate;
      }
    }

    _phase = UpdatePhase.checking;
    _error = null;
    _statusMessage = null;
    notifyListeners();

    try {
      final release = await service.fetchLatestRelease();
      _writeCache(release);
      _lastChecked = DateTime.now();
      _applyRelease(release);
      return hasUpdate;
    } on UpdateException catch (e) {
      _error = e.message;
      _phase = UpdatePhase.error;
      _statusMessage = null;
      _lastChecked = DateTime.now();
      notifyListeners();
      return false;
    } catch (e) {
      _error = 'Could not check for updates: $e';
      _phase = UpdatePhase.error;
      _statusMessage = null;
      _lastChecked = DateTime.now();
      notifyListeners();
      return false;
    }
  }

  void _applyRelease(AppRelease? release) {
    _latestRelease = release;
    _error = null;
    _statusMessage = null;
    if (release != null && hasUpdate) {
      _phase = UpdatePhase.available;
    } else {
      _phase = UpdatePhase.upToDate;
    }
    notifyListeners();
  }

  /// True only once per app session, when the startup notice should be shown.
  bool shouldPromptOnStartup() {
    if (_startupPromptShown) return false;
    if (!notifyOnStartup) return false;
    final release = _latestRelease;
    if (release == null || !hasUpdate) return false;
    if (skippedVersion == release.version) return false;
    _startupPromptShown = true;
    return true;
  }

  Future<void> skipCurrentVersion() async {
    final release = _latestRelease;
    if (release == null) return;
    await prefs.setString(_kSkippedVersion, release.version);
    notifyListeners();
  }

  Future<void> installUpdate() async {
    final release = _latestRelease;
    if (release == null || !hasUpdate) return;
    if (_phase == UpdatePhase.downloading) return;

    _phase = UpdatePhase.downloading;
    _error = null;
    _statusMessage = 'Preparing update…';
    _downloadProgress = 0;
    _downloadedBytes = 0;
    _totalBytes = 0;
    notifyListeners();

    try {
      final result = await installer.install(
        release,
        onStage: (stage) {
          _statusMessage = stage;
          notifyListeners();
        },
        onProgress: (received, total) {
          _downloadedBytes = received;
          _totalBytes = total > 0 ? total : 0;
          _downloadProgress =
              total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : 0.0;
          notifyListeners();
        },
      );
      _phase = UpdatePhase.available;
      switch (result) {
        case UpdateInstallResult.needsPermission:
          _statusMessage =
              'Allow Jellybris to install unknown apps in Android settings, then tap "Update" again.';
          break;
        case UpdateInstallResult.openedReleasePage:
          _statusMessage =
              'Opened the GitHub release page to download this update manually.';
          break;
        case UpdateInstallResult.started:
          _statusMessage =
              'The Android installer was opened. Confirm the update there.';
          break;
      }
      notifyListeners();
    } on UpdateException catch (e) {
      _phase = UpdatePhase.available;
      _statusMessage = null;
      _error = e.message;
      notifyListeners();
    } catch (e) {
      _phase = UpdatePhase.available;
      _statusMessage = null;
      _error = 'Update failed: $e';
      notifyListeners();
    }
  }

  Future<void> openReleasePage() async {
    final url = _latestRelease?.htmlUrl.isNotEmpty == true
        ? _latestRelease!.htmlUrl
        : jellybrisReleasesPage;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      logger.w('Could not open $url: $e');
    }
  }

  _CachedRelease? _readCache() {
    final raw = prefs.getString(_kCacheJson);
    if (raw == null) return null;
    final savedAt = prefs.getInt(_kCacheTime) ?? 0;
    final age = DateTime.now().millisecondsSinceEpoch - savedAt;
    if (age < 0 || age > _cacheTtl.inMilliseconds) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded == null) return _CachedRelease(null);
      if (decoded is Map) {
        return _CachedRelease(
            AppRelease.fromJson(Map<String, dynamic>.from(decoded)));
      }
    } catch (e) { logger.w('Swallowed error in updateProvider.dart: $e'); }
    return null;
  }

  void _writeCache(AppRelease? release) {
    prefs.setString(_kCacheJson, release == null ? 'null' : encodeRelease(release));
    prefs.setInt(_kCacheTime, DateTime.now().millisecondsSinceEpoch);
  }
}

class _CachedRelease {
  final AppRelease? release;

  const _CachedRelease(this.release);
}
