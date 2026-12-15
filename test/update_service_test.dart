import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/providers/updateProvider.dart';
import 'package:jellybris/services/update_installer.dart';
import 'package:jellybris/services/update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockGitHub {
  late HttpServer server;
  int requestCount = 0;
  Map<String, dynamic>? latestReleaseJson;
  int latestStatus = 200;
  String latestErrorBody = '{"message":"API rate limit exceeded"}';
  Uint8List? downloadBytes;
  String? checksumText;
  int downloadRequests = 0;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requestCount++;
      final path = request.uri.path;
      final response = request.response;
      response.headers.contentType = ContentType.json;
      if (path == '/repos/Amaru221/Jellybris/releases/latest') {
        response.statusCode = latestStatus;
        if (latestStatus == 200) {
          response.write(jsonEncode(latestReleaseJson));
        } else {
          response.write(latestErrorBody);
        }
      } else if (path == '/download/app.zip') {
        downloadRequests++;
        response.headers.contentType = ContentType.binary;
        response.add(downloadBytes ?? <int>[]);
      } else if (path == '/download/app.zip.sha256') {
        response.headers.contentType = ContentType.text;
        response.write(checksumText ?? '');
      } else {
        response.statusCode = 404;
        response.write('{"message":"Not Found"}');
      }
      await response.close();
    });
  }

  String get baseUrl => 'http://127.0.0.1:${server.port}';

  String get downloadBase => baseUrl;

  Future<void> close() => server.close(force: true);
}

Map<String, dynamic> _releaseJson({
  String tag = 'v2.1.0',
  List<Map<String, dynamic>>? assets,
}) {
  final base = 'http://127.0.0.1/download';
  return {
    'tag_name': tag,
    'name': 'Jellybris $tag',
    'body': '## Changes\n- Test release',
    'html_url': 'https://github.com/Amaru221/Jellybris/releases/tag/$tag',
    'published_at': '2026-12-15T12:00:00Z',
    'prerelease': false,
    'assets': assets ??
        [
          {
            'name': 'Jellybris-Windows-x64.zip',
            'browser_download_url': '$base/Jellybris-Windows-x64.zip',
            'size': 120,
          },
          {
            'name': 'Jellybris-Windows-x64.zip.sha256',
            'browser_download_url': '$base/Jellybris-Windows-x64.zip.sha256',
            'size': 80,
          },
          {
            'name': 'Jellybris-Android.apk',
            'browser_download_url': '$base/Jellybris-Android.apk',
            'size': 120,
          },
          {
            'name': 'Jellybris-Linux-x64.AppImage',
            'browser_download_url': '$base/Jellybris-Linux-x64.AppImage',
            'size': 120,
          },
          {
            'name': 'Jellybris-Linux-x64.tar.gz',
            'browser_download_url': '$base/Jellybris-Linux-x64.tar.gz',
            'size': 120,
          },
          {
            'name': 'Jellybris-macOS-universal.zip',
            'browser_download_url': '$base/Jellybris-macOS-universal.zip',
            'size': 120,
          },
        ],
  };
}

class _FakeInstaller extends UpdateInstaller {
  _FakeInstaller(
    super.service, {
    this.auto = true,
    this.result = UpdateInstallResult.started,
    this.throwMessage,
  });

  bool auto;
  UpdateInstallResult result;
  String? throwMessage;
  int installCalls = 0;
  int openReleaseCalls = 0;

  @override
  bool canAutoInstall(AppRelease release) => auto;

  @override
  ReleaseAsset? assetFor(AppRelease release) {
    if (!auto || release.assets.isEmpty) return null;
    return release.assets.firstWhere(
      (a) => a.name == 'Jellybris-Windows-x64.zip',
      orElse: () => release.assets.first,
    );
  }

  @override
  Future<UpdateInstallResult> install(
    AppRelease release, {
    void Function(int received, int total)? onProgress,
    void Function(String stage)? onStage,
  }) async {
    installCalls++;
    onStage?.call('Downloading test asset…');
    onProgress?.call(25, 100);
    await Future<void>.delayed(Duration.zero);
    onProgress?.call(100, 100);
    if (throwMessage != null) throw UpdateException(throwMessage!);
    if (!auto) return UpdateInstallResult.openedReleasePage;
    return result;
  }

  @override
  Future<void> openReleasePage(AppRelease release) async {
    openReleaseCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // flutter_test replaces the global HttpClient with a mock that answers 400;
  // these tests talk to a real loopback server instead.
  HttpOverrides.global = null;

  group('version comparison', () {
    test('compares semantic versions and tags', () {
      expect(isNewerVersion('v2.1.0', '2.0.0'), isTrue);
      expect(isNewerVersion('2.0.1', '2.0.0'), isTrue);
      expect(isNewerVersion('2.0.0', '2.0.0'), isFalse);
      expect(isNewerVersion('2.0.0', '2.0.1'), isFalse);
      expect(isNewerVersion('2.0.0', ''), isFalse);
      expect(isNewerVersion('2.10.0', '2.9.9'), isTrue);
      expect(isNewerVersion('v3.0.0', '2.99.99'), isTrue);
    });

    test('handles pre-release precedence', () {
      expect(isNewerVersion('2.1.0', '2.1.0-beta.1'), isTrue);
      expect(isNewerVersion('2.1.0-beta.2', '2.1.0-beta.1'), isTrue);
      expect(isNewerVersion('2.1.0-beta.1', '2.1.0'), isFalse);
      expect(isNewerVersion('2.1.0-alpha', '2.1.0-beta'), isFalse);
    });

    test('app version parses build metadata', () {
      final v = AppVersion.parse('v2.3.4+17');
      expect(v.major, 2);
      expect(v.minor, 3);
      expect(v.patch, 4);
      expect(v.isPrerelease, isFalse);
      expect(v.toString(), '2.3.4');
    });
  });

  group('asset selection', () {
    final assets = [
      const ReleaseAsset(
          name: 'Jellybris-Windows-x64.zip',
          downloadUrl: 'https://example.com/win.zip'),
      const ReleaseAsset(
          name: 'Jellybris-Windows-x64.zip.sha256',
          downloadUrl: 'https://example.com/win.zip.sha256'),
      const ReleaseAsset(
          name: 'Jellybris-Android.apk',
          downloadUrl: 'https://example.com/app.apk'),
      const ReleaseAsset(
          name: 'Jellybris-Linux-x64.AppImage',
          downloadUrl: 'https://example.com/app.AppImage'),
      const ReleaseAsset(
          name: 'Jellybris-Linux-x64.tar.gz',
          downloadUrl: 'https://example.com/app.tar.gz'),
      const ReleaseAsset(
          name: 'Jellybris-macOS-universal.zip',
          downloadUrl: 'https://example.com/mac.zip'),
      const ReleaseAsset(
          name: 'release-notes.txt',
          downloadUrl: 'https://example.com/notes.txt'),
    ];

    test('picks the right asset per platform', () {
      expect(selectAssetForPlatform(UpdatePlatform.windows, assets)?.name,
          'Jellybris-Windows-x64.zip');
      expect(selectAssetForPlatform(UpdatePlatform.android, assets)?.name,
          'Jellybris-Android.apk');
      expect(selectAssetForPlatform(UpdatePlatform.linux, assets)?.name,
          'Jellybris-Linux-x64.tar.gz');
      expect(
          selectAssetForPlatform(UpdatePlatform.linux, assets,
              linuxAppImage: true)
              ?.name,
          'Jellybris-Linux-x64.AppImage');
      expect(selectAssetForPlatform(UpdatePlatform.macos, assets)?.name,
          'Jellybris-macOS-universal.zip');
      expect(selectAssetForPlatform(UpdatePlatform.ios, assets), isNull);
    });

    test('never picks checksum or notes files', () {
      final wrongPlatform = [
        const ReleaseAsset(
            name: 'Jellybris-Windows-x64.zip.sha256',
            downloadUrl: 'https://example.com/win.zip.sha256'),
      ];
      expect(selectAssetForPlatform(UpdatePlatform.windows, wrongPlatform),
          isNull);
    });

    test('macOS falls back to dmg when no zip exists', () {
      final dmgOnly = [
        const ReleaseAsset(
            name: 'Jellybris-macOS-arm64.dmg',
            downloadUrl: 'https://example.com/mac.dmg'),
      ];
      expect(selectAssetForPlatform(UpdatePlatform.macos, dmgOnly)?.name,
          'Jellybris-macOS-arm64.dmg');
    });
  });

  group('checksum parsing', () {
    test('accepts hash plus filename and plain hash', () {
      final hash = 'a' * 64;
      expect(parseSha256Text('$hash  Jellybris-Windows-x64.zip'), hash);
      expect(parseSha256Text('${'B' * 64}\n'), 'b' * 64);
      expect(parseSha256Text('not a checksum'), isNull);
    });
  });

  group('AppRelease', () {
    test('parses GitHub payload and round-trips through cache encoding', () {
      final release = AppRelease.fromJson(_releaseJson());
      expect(release.tag, 'v2.1.0');
      expect(release.version, '2.1.0');
      expect(release.displayVersion, 'v2.1.0');
      expect(release.assets, hasLength(6));
      expect(release.body, contains('Test release'));
      expect(release.htmlUrl, contains('/releases/tag/v2.1.0'));

      final decoded = decodeRelease(encodeRelease(release));
      expect(decoded, isNotNull);
      expect(decoded!.version, release.version);
      expect(decoded.assets.first.name, release.assets.first.name);
    });
  });

  group('UpdateService against local GitHub mock', () {
    late _MockGitHub github;
    late UpdateService service;

    setUp(() async {
      github = _MockGitHub();
      await github.start();
      service = UpdateService(apiBaseUrl: github.baseUrl);
    });

    tearDown(() async {
      await github.close();
    });

    test('detects a newer release', () async {
      github.latestReleaseJson = _releaseJson();
      final release = await service.fetchLatestRelease();
      expect(release, isNotNull);
      expect(release!.version, '2.1.0');
      expect(await service.checkForUpdate(currentVersion: '2.0.0'), isNotNull);
      expect(await service.checkForUpdate(currentVersion: '2.1.0'), isNull);
    });

    test('returns null when there is no published release', () async {
      github.latestStatus = 404;
      expect(await service.fetchLatestRelease(), isNull);
    });

    test('surfaces GitHub API errors', () async {
      github.latestStatus = 403;
      await expectLater(
        service.fetchLatestRelease(),
        throwsA(isA<UpdateException>().having(
          (e) => e.message,
          'message',
          contains('API rate limit exceeded'),
        )),
      );
    });

    test('downloads an asset and verifies its sha256', () async {
      final bytes = Uint8List.fromList(List<int>.generate(4096, (i) => i % 251));
      final hash = crypto.sha256.convert(bytes).toString();
      github.downloadBytes = bytes;
      github.checksumText = '$hash  app.zip';

      final asset = ReleaseAsset(
        name: 'app.zip',
        downloadUrl: '${github.downloadBase}/download/app.zip',
        size: bytes.length,
      );
      final checksumAsset = ReleaseAsset(
        name: 'app.zip.sha256',
        downloadUrl: '${github.downloadBase}/download/app.zip.sha256',
      );
      final temp = await Directory.systemTemp.createTemp('jellybris_update_test');
      addTearDown(() async {
        if (await temp.exists()) await temp.delete(recursive: true);
      });

      final progress = <int>[];
      final file = await service.downloadAsset(
        asset: asset,
        destination: temp,
        onProgress: (received, total) => progress.add(received),
      );
      expect(await file.length(), bytes.length);
      expect(file.path, endsWith('app.zip'));
      expect(progress, isNotEmpty);
      expect(github.downloadRequests, 1);

      final expected = await service.fetchExpectedSha256(
          [asset, checksumAsset], asset);
      expect(expected, hash);
      expect(await sha256OfFile(file), hash);
    });
  });

  group('UpdateChangeNotifier', () {
    late _MockGitHub github;
    late UpdateService service;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      github = _MockGitHub();
      await github.start();
      service = UpdateService(apiBaseUrl: github.baseUrl);
    });

    tearDown(() async {
      await github.close();
    });

    UpdateChangeNotifier makeController({
      String currentVersion = '2.0.0',
      _FakeInstaller? installer,
    }) {
      final fake = installer ?? _FakeInstaller(service);
      return UpdateChangeNotifier(
        service: service,
        installer: fake,
        prefs: prefs,
        currentVersionOverride: currentVersion,
      );
    }

    test('manual check reports available update and notifies listeners',
        () async {
      github.latestReleaseJson = _releaseJson();
      final controller = makeController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      final available = await controller.check(manual: true);
      expect(available, isTrue);
      expect(controller.phase, UpdatePhase.available);
      expect(controller.hasUpdate, isTrue);
      expect(controller.latestRelease!.displayVersion, 'v2.1.0');
      expect(controller.assetName, 'Jellybris-Windows-x64.zip');
      expect(controller.canAutoInstall, isTrue);
      expect(notifications, greaterThanOrEqualTo(2));
    });

    test('reports up to date when installed version is current', () async {
      github.latestReleaseJson = _releaseJson(tag: 'v2.0.0');
      final controller = makeController();
      final available = await controller.check(manual: true);
      expect(available, isFalse);
      expect(controller.phase, UpdatePhase.upToDate);
      expect(controller.hasUpdate, isFalse);
    });

    test('reports errors without throwing', () async {
      github.latestStatus = 403;
      final controller = makeController();
      final available = await controller.check(manual: true);
      expect(available, isFalse);
      expect(controller.phase, UpdatePhase.error);
      expect(controller.error, contains('API rate limit exceeded'));
    });

    test('startup prompt appears once unless the version was skipped',
        () async {
      github.latestReleaseJson = _releaseJson();
      final controller = makeController();
      await controller.check(manual: true);

      expect(controller.shouldPromptOnStartup(), isTrue);
      expect(controller.shouldPromptOnStartup(), isFalse);

      await controller.skipCurrentVersion();
      expect(controller.skippedVersion, '2.1.0');
      final second = makeController();
      await second.check(manual: true);
      expect(second.shouldPromptOnStartup(), isFalse);
    });

    test('startup prompt respects the notification toggle', () async {
      github.latestReleaseJson = _releaseJson();
      final controller = makeController();
      await controller.check(manual: true);
      controller.notifyOnStartup = false;
      expect(controller.shouldPromptOnStartup(), isFalse);
      expect(prefs.getBool('updateNotifyOnStartup'), isFalse);
    });

    test('non-manual checks reuse the cached response', () async {
      github.latestReleaseJson = _releaseJson();
      final controller = makeController();
      await controller.check(manual: true);
      final requestsAfterFirst = github.requestCount;

      final available = await controller.check();
      expect(available, isTrue);
      expect(github.requestCount, requestsAfterFirst);
      expect(controller.phase, UpdatePhase.available);
    });

    test('installUpdate reports progress and Android installer state',
        () async {
      github.latestReleaseJson = _releaseJson();
      final installer = _FakeInstaller(service);
      final controller = makeController(installer: installer);
      await controller.check(manual: true);

      await controller.installUpdate();
      expect(installer.installCalls, 1);
      expect(controller.phase, UpdatePhase.available);
      expect(controller.statusMessage, contains('Android installer'));
      expect(controller.downloadedBytes, 100);
      expect(controller.totalBytes, 100);
      expect(controller.error, isNull);
    });

    test('installUpdate surfaces UpdateException and stays retryable',
        () async {
      github.latestReleaseJson = _releaseJson();
      final installer =
          _FakeInstaller(service, throwMessage: 'Checksum mismatch');
      final controller = makeController(installer: installer);
      await controller.check(manual: true);

      await controller.installUpdate();
      expect(controller.phase, UpdatePhase.available);
      expect(controller.error, 'Checksum mismatch');
      expect(controller.hasUpdate, isTrue);
    });

    test('installUpdate handles permission request state', () async {
      github.latestReleaseJson = _releaseJson();
      final installer = _FakeInstaller(
          service, result: UpdateInstallResult.needsPermission);
      final controller = makeController(installer: installer);
      await controller.check(manual: true);

      await controller.installUpdate();
      expect(controller.statusMessage, contains('Allow Jellybris'));
    });

    test('installUpdate opens release page when no asset is installable',
        () async {
      github.latestReleaseJson = _releaseJson();
      final installer = _FakeInstaller(service, auto: false);
      final controller = makeController(installer: installer);
      await controller.check(manual: true);
      expect(controller.canAutoInstall, isFalse);

      await controller.installUpdate();
      expect(controller.statusMessage, contains('GitHub release page'));
    });
  });
}
