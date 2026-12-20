// GitHub Releases update checker for Jellybris.
//
// Talks to the public GitHub API of Amaru221/Jellybris, compares the latest
// release tag with the installed version and picks the right download asset
// for the current platform.
//
// Release asset naming contract (see docs/updates.md):
//   Windows  Jellybris-Windows-x64.zip        (plus .sha256)
//   Android  Jellybris-Android.apk            (plus .sha256)
//   Linux    Jellybris-Linux-x64.AppImage     (when running as AppImage)
//            Jellybris-Linux-x64.tar.gz       (portable bundle)
//   macOS    Jellybris-macOS-<arch>.zip | .dmg
//   iOS      no installable asset: opens the release page.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

import 'package:jellybris/services/tls_policy.dart';
import 'package:jellybris/variables.dart';

const String jellybrisRepoOwner = 'Amaru221';
const String jellybrisRepoName = 'Jellybris';
const String jellybrisReleasesPage =
    'https://github.com/$jellybrisRepoOwner/$jellybrisRepoName/releases/latest';

/// Default GitHub API base. Overridable at build time with
/// `--dart-define=JELLYBRIS_UPDATE_API_BASE=http://localhost:8099` so the
/// updater can be exercised against a local mock server.
const String defaultUpdateApiBase = String.fromEnvironment(
  'JELLYBRIS_UPDATE_API_BASE',
  defaultValue: 'https://api.github.com',
);

enum UpdatePlatform { windows, android, linux, ios, macos, other }

UpdatePlatform currentUpdatePlatform() {
  if (Platform.isWindows) return UpdatePlatform.windows;
  if (Platform.isAndroid) return UpdatePlatform.android;
  if (Platform.isLinux) return UpdatePlatform.linux;
  if (Platform.isIOS) return UpdatePlatform.ios;
  if (Platform.isMacOS) return UpdatePlatform.macos;
  return UpdatePlatform.other;
}

class UpdateException implements Exception {
  final String message;

  const UpdateException(this.message);

  @override
  String toString() => message;
}

/// Semantic version used only to compare release tags with the installed
/// version. Build metadata (`+N`) is ignored; pre-release identifiers follow
/// SemVer precedence (a pre-release is older than the same stable version).
class AppVersion implements Comparable<AppVersion> {
  final int major;
  final int minor;
  final int patch;
  final List<String> prerelease;

  const AppVersion(this.major, this.minor, this.patch, this.prerelease);

  factory AppVersion.parse(String input) {
    var text = input.trim();
    if (text.startsWith('v') || text.startsWith('V')) {
      text = text.substring(1);
    }
    final plus = text.indexOf('+');
    if (plus >= 0) text = text.substring(0, plus);
    var prerelease = <String>[];
    final dash = text.indexOf('-');
    if (dash >= 0) {
      prerelease = text
          .substring(dash + 1)
          .split('.')
          .where((s) => s.isNotEmpty)
          .toList();
      text = text.substring(0, dash);
    }
    final parts = text.split('.');
    int part(int i) {
      if (i >= parts.length) return 0;
      final digits = parts[i].replaceAll(RegExp(r'[^0-9]'), '');
      return int.tryParse(digits) ?? 0;
    }

    return AppVersion(part(0), part(1), part(2), prerelease);
  }

  bool get isPrerelease => prerelease.isNotEmpty;

  @override
  int compareTo(AppVersion other) {
    final core = [major, minor, patch];
    final otherCore = [other.major, other.minor, other.patch];
    for (var i = 0; i < 3; i++) {
      if (core[i] != otherCore[i]) return core[i].compareTo(otherCore[i]);
    }
    if (prerelease.isEmpty && other.prerelease.isEmpty) return 0;
    if (prerelease.isEmpty) return 1;
    if (other.prerelease.isEmpty) return -1;
    final length =
        prerelease.length < other.prerelease.length
            ? prerelease.length
            : other.prerelease.length;
    for (var i = 0; i < length; i++) {
      final a = prerelease[i];
      final b = other.prerelease[i];
      final aNum = int.tryParse(a);
      final bNum = int.tryParse(b);
      int result;
      if (aNum != null && bNum != null) {
        result = aNum.compareTo(bNum);
      } else if (aNum != null) {
        result = -1;
      } else if (bNum != null) {
        result = 1;
      } else {
        result = a.compareTo(b);
      }
      if (result != 0) return result;
    }
    return prerelease.length.compareTo(other.prerelease.length);
  }

  @override
  String toString() {
    final base = '$major.$minor.$patch';
    return prerelease.isEmpty ? base : '$base-${prerelease.join('.')}';
  }
}

/// Returns true when [candidate] (e.g. `v2.1.0`) is newer than [current]
/// (e.g. `2.0.0`).
bool isNewerVersion(String candidate, String current) {
  if (current.trim().isEmpty) return false;
  return AppVersion.parse(candidate).compareTo(AppVersion.parse(current)) > 0;
}

class ReleaseAsset {
  final String name;
  final String downloadUrl;
  final int size;
  final String? contentType;

  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    this.size = 0,
    this.contentType,
  });

  factory ReleaseAsset.fromJson(Map<String, dynamic> json) {
    return ReleaseAsset(
      name: (json['name'] ?? '').toString(),
      downloadUrl: (json['browser_download_url'] ?? '').toString(),
      size: json['size'] is num ? (json['size'] as num).toInt() : 0,
      contentType: json['content_type']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'browser_download_url': downloadUrl,
        'size': size,
        'content_type': contentType,
      };
}

class AppRelease {
  final String tag;
  final String version;
  final String name;
  final String body;
  final String htmlUrl;
  final DateTime? publishedAt;
  final bool prerelease;
  final List<ReleaseAsset> assets;

  const AppRelease({
    required this.tag,
    required this.version,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.assets,
    this.publishedAt,
    this.prerelease = false,
  });

  String get displayVersion => 'v$version';

  factory AppRelease.fromJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] ?? '').toString();
    final normalizedTag = tag.trim();
    final version = normalizedTag.replaceFirst(RegExp(r'^[vV]'), '');
    final rawDate = json['published_at']?.toString();
    final rawAssets = json['assets'];
    final assets = <ReleaseAsset>[];
    if (rawAssets is List) {
      for (final item in rawAssets) {
        if (item is Map) {
          assets.add(ReleaseAsset.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return AppRelease(
      tag: normalizedTag,
      version: version,
      name: (json['name'] ?? normalizedTag).toString(),
      body: (json['body'] ?? '').toString(),
      htmlUrl: (json['html_url'] ?? jellybrisReleasesPage).toString(),
      publishedAt: rawDate == null ? null : DateTime.tryParse(rawDate),
      prerelease: json['prerelease'] == true,
      assets: assets,
    );
  }

  Map<String, dynamic> toJson() => {
        'tag_name': tag,
        'name': name,
        'body': body,
        'html_url': htmlUrl,
        'published_at': publishedAt?.toIso8601String(),
        'prerelease': prerelease,
        'assets': assets.map((a) => a.toJson()).toList(),
      };
}

bool _isUsableAsset(ReleaseAsset asset) {
  final name = asset.name.toLowerCase();
  if (name.isEmpty || asset.downloadUrl.isEmpty) return false;
  return !name.endsWith('.sha256') &&
      !name.endsWith('.sha512') &&
      !name.endsWith('.sig') &&
      !name.endsWith('.txt') &&
      !name.endsWith('.blockmap');
}

ReleaseAsset? _pickAsset(
  List<ReleaseAsset> assets,
  RegExp pattern, {
  List<String> prefer = const [],
}) {
  final matches = assets
      .where((a) => pattern.hasMatch(a.name.toLowerCase()))
      .toList();
  if (matches.isEmpty) return null;
  for (final keyword in prefer) {
    for (final asset in matches) {
      if (asset.name.toLowerCase().contains(keyword)) return asset;
    }
  }
  return matches.first;
}

/// Picks the asset that the current platform can install. Returns null when
/// the release has no auto-installable asset for [platform] (for example iOS,
/// or a Linux desktop that is not running as AppImage without a tarball).
ReleaseAsset? selectAssetForPlatform(
  UpdatePlatform platform,
  List<ReleaseAsset> assets, {
  bool linuxAppImage = false,
}) {
  final usable = assets.where(_isUsableAsset).toList();
  switch (platform) {
    case UpdatePlatform.windows:
      return _pickAsset(usable, RegExp(r'(windows|win).*\.zip$'),
          prefer: const ['x64', 'amd64', 'x86_64']);
    case UpdatePlatform.android:
      return _pickAsset(usable, RegExp(r'\.apk$'),
          prefer: const ['android', 'universal', 'arm64']);
    case UpdatePlatform.linux:
      if (linuxAppImage) {
        return _pickAsset(usable, RegExp(r'\.appimage$'),
            prefer: const ['linux', 'x64', 'x86_64']);
      }
      return _pickAsset(usable, RegExp(r'(linux|ubuntu).*\.(tar\.gz|tgz)$'),
          prefer: const ['x64', 'x86_64']);
    case UpdatePlatform.macos:
      return _pickAsset(usable, RegExp(r'(macos|darwin|osx).*\.zip$'),
              prefer: const ['universal', 'arm64', 'x64']) ??
          _pickAsset(usable, RegExp(r'(macos|darwin|osx).*\.dmg$'),
              prefer: const ['universal', 'arm64', 'x64']);
    case UpdatePlatform.ios:
    case UpdatePlatform.other:
      return null;
  }
}

/// Parses the first SHA-256 digest found in a checksum file (accepts both
/// `<hash>  <file>` and plain `<hash>` formats).
String? parseSha256Text(String text) {
  final match = RegExp(r'([a-fA-F0-9]{64})').firstMatch(text);
  if (match == null) return null;
  return match.group(1)!.toLowerCase();
}

Future<String> sha256OfFile(File file) async {
  final digest = await sha256.bind(file.openRead()).first;
  return digest.toString();
}

class UpdateService {
  UpdateService({
    Dio? dio,
    this.owner = jellybrisRepoOwner,
    this.repo = jellybrisRepoName,
    String? apiBaseUrl,
  })  : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
              sendTimeout: const Duration(seconds: 20),
              headers: {
                'Accept': 'application/vnd.github+json',
                'User-Agent': 'Jellybris-UpdateChecker',
              },
              validateStatus: (status) =>
                  status != null && status < 500 ? true : false,
            )),
        _apiBase = (apiBaseUrl ?? defaultUpdateApiBase).replaceAll(
          RegExp(r'/+$'),
          '',
        );

  final Dio _dio;
  final String owner;
  final String repo;
  final String _apiBase;

  /// Rejects plain http:// external URLs (only loopback dev/mock servers are
  /// tolerated). TLS certificates are validated strictly by [TlsPolicy].
  void _ensureAllowedUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !TlsPolicy.isExternalUrlAllowed(uri)) {
      throw UpdateException('Refusing insecure update URL: $url');
    }
  }

  /// Latest stable release published on GitHub. Returns null when the
  /// repository has no published release yet (HTTP 404).
  Future<AppRelease?> fetchLatestRelease() async {
    final url = '$_apiBase/repos/$owner/$repo/releases/latest';
    _ensureAllowedUrl(url);
    Response<dynamic> response;
    try {
      response = await _dio.get<dynamic>(url);
    } on DioException catch (e) {
      throw UpdateException(_dioMessage(e));
    } catch (e) {
      throw UpdateException('Could not reach GitHub: $e');
    }

    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      final data = response.data;
      String? apiMessage;
      if (data is Map && data['message'] != null) {
        apiMessage = data['message'].toString();
      }
      throw UpdateException(
        apiMessage?.isNotEmpty == true
            ? 'GitHub API error (${response.statusCode}): $apiMessage'
            : 'GitHub API error (${response.statusCode}).',
      );
    }

    final data = response.data;
    if (data is! Map) {
      throw const UpdateException('Unexpected response from GitHub.');
    }
    final release = AppRelease.fromJson(Map<String, dynamic>.from(data));
    if (release.version.isEmpty) {
      throw const UpdateException('The GitHub release has no version tag.');
    }
    return release;
  }

  /// Returns the latest release when it is newer than [currentVersion],
  /// otherwise null.
  Future<AppRelease?> checkForUpdate({required String currentVersion}) async {
    final release = await fetchLatestRelease();
    if (release == null) return null;
    return isNewerVersion(release.version, currentVersion) ? release : null;
  }

  String _dioMessage(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Connection to GitHub timed out.';
      case DioExceptionType.connectionError:
        return 'No connection to GitHub.';
      case DioExceptionType.badCertificate:
        return 'GitHub TLS certificate could not be validated.';
      default:
        return e.message?.isNotEmpty == true
            ? e.message!
            : 'Could not reach GitHub.';
    }
  }

  /// Downloads [asset] into [destination] and returns the saved file.
  Future<File> downloadAsset({
    required ReleaseAsset asset,
    required Directory destination,
    void Function(int received, int total)? onProgress,
  }) async {
    await destination.create(recursive: true);
    final fileName = p.basename(asset.name);
    if (fileName.isEmpty) {
      throw const UpdateException('The release asset has an invalid name.');
    }
    _ensureAllowedUrl(asset.downloadUrl);
    final target = File(p.join(destination.path, fileName));
    if (await target.exists()) await target.delete();

    final client = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(minutes: 30),
      headers: {'User-Agent': 'Jellybris-UpdateChecker'},
      followRedirects: true,
      maxRedirects: 8,
      validateStatus: (status) => status != null && status < 400,
    ));
    try {
      await client.download(
        asset.downloadUrl,
        target.path,
        onReceiveProgress: onProgress,
      );
      return target;
    } on DioException catch (e) {
      if (await target.exists()) {
        try {
          await target.delete();
        } catch (e) { logger.w('Swallowed error in update_service.dart: $e'); }
      }
      throw UpdateException(
          'Could not download ${asset.name}: ${_dioMessage(e)}');
    }
  }

  /// Downloads the `<asset>.sha256` companion when the release publishes one.
  Future<String?> fetchExpectedSha256(
    List<ReleaseAsset> assets,
    ReleaseAsset asset,
  ) async {
    final expectedName = '${asset.name}.sha256'.toLowerCase();
    ReleaseAsset? checksumAsset;
    for (final candidate in assets) {
      if (candidate.name.toLowerCase() == expectedName) {
        checksumAsset = candidate;
        break;
      }
    }
    if (checksumAsset == null) return null;
    _ensureAllowedUrl(checksumAsset.downloadUrl);

    Response<String> response;
    try {
      response = await _dio.get<String>(
        checksumAsset.downloadUrl,
        options: Options(responseType: ResponseType.plain),
      );
    } on DioException catch (e) {
      throw UpdateException(
          'Could not fetch the checksum for ${asset.name}: ${_dioMessage(e)}');
    }
    if (response.statusCode != 200) {
      throw UpdateException(
          'Could not fetch the checksum for ${asset.name} (HTTP ${response.statusCode}).');
    }
    final digest = parseSha256Text(response.data ?? '');
    if (digest == null) {
      throw UpdateException(
          'The checksum file for ${asset.name} is invalid.');
    }
    return digest;
  }
}

/// Small helper used by tests and logs to serialize a release.
String encodeRelease(AppRelease release) => jsonEncode(release.toJson());

AppRelease? decodeRelease(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      return AppRelease.fromJson(Map<String, dynamic>.from(decoded));
    }
  } catch (e) { logger.w('Swallowed error in update_service.dart: $e'); }
  return null;
}
