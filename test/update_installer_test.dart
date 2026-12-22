import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/update_installer.dart';
import 'package:jellybris/services/update_service.dart';
import 'package:path/path.dart' as p;

class _FakeUpdateService extends UpdateService {
  _FakeUpdateService({
    required this.archiveBytes,
    this.expectedSha256,
  });

  final Uint8List archiveBytes;
  final String? expectedSha256;
  int downloads = 0;

  @override
  Future<File> downloadAsset({
    required ReleaseAsset asset,
    required Directory destination,
    void Function(int received, int total)? onProgress,
  }) async {
    downloads++;
    final file = File(p.join(destination.path, p.basename(asset.name)));
    await file.writeAsBytes(archiveBytes);
    return file;
  }

  @override
  Future<String?> fetchExpectedSha256(
    List<ReleaseAsset> assets,
    ReleaseAsset asset,
  ) async {
    return expectedSha256;
  }
}

Uint8List _zipWithEntries(Map<String, String> entries) {
  final archive = Archive();
  entries.forEach((name, content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

AppRelease _windowsRelease(String assetName) => AppRelease(
      tag: 'v9.9.9',
      version: '9.9.9',
      name: 'Test release',
      body: '',
      htmlUrl: 'https://github.com/Amaru221/Jellybris/releases/tag/v9.9.9',
      assets: [
        ReleaseAsset(
          name: assetName,
          downloadUrl: 'https://example.com/$assetName',
          size: 100,
        ),
        ReleaseAsset(
          name: '$assetName.sha256',
          downloadUrl: 'https://example.com/$assetName.sha256',
        ),
      ],
    );

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('jb_update_installer_test');
  });

  tearDown(() async {
    try {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  UpdateInstaller installerFor(_FakeUpdateService service) => UpdateInstaller(
        service,
        platformOverride: UpdatePlatform.windows,
        temporaryDirectoryResolver: () async => tempDir,
      );

  test('installer fails closed when the release has no SHA-256 checksum',
      () async {
    final bytes = _zipWithEntries({'Jellybris/jellybris.exe': 'exe'});
    final service = _FakeUpdateService(archiveBytes: bytes, expectedSha256: null);
    final installer = installerFor(service);
    final release = _windowsRelease('Jellybris-Windows-x64.zip');

    await expectLater(
      installer.install(release),
      throwsA(isA<UpdateException>().having(
        (e) => e.message,
        'message',
        contains('SHA-256'),
      )),
    );
    expect(service.downloads, 1);
    final staged = Directory(p.join(tempDir.path, 'jellybris_update', '9.9.9'));
    final leftovers = staged.existsSync()
        ? staged
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.zip'))
            .toList()
        : <File>[];
    expect(leftovers, isEmpty);
  });

  test('installer cancels installation when SHA-256 does not match', () async {
    final bytes = _zipWithEntries({'Jellybris/jellybris.exe': 'exe'});
    final service = _FakeUpdateService(
      archiveBytes: bytes,
      expectedSha256: '0' * 64,
    );
    final installer = installerFor(service);
    final release = _windowsRelease('Jellybris-Windows-x64.zip');

    await expectLater(
      installer.install(release),
      throwsA(isA<UpdateException>().having(
        (e) => e.message,
        'message',
        contains('SHA-256 verification'),
      )),
    );
    expect(service.downloads, 1);
  });

  test('windows update helper runs outside the install folder and retries',
      () {
    final source = File('lib/services/update_installer.dart').readAsStringSync();
    expect(source, contains(r'Set-Location -LiteralPath \$env:TEMP'));
    expect(source, contains('-WorkingDirectory'));
    expect(source, contains('The installation folder is still in use'));
    expect(source, contains('_exitForUpdate'));
  });

  test('installer rejects zip-slip packages even with a valid checksum',
      () async {
    final bytes = _zipWithEntries({
      'Jellybris/jellybris.exe': 'exe',
      '../evil.exe': 'evil',
    });
    final hash = await _sha256Bytes(bytes);
    final service = _FakeUpdateService(
      archiveBytes: bytes,
      expectedSha256: hash,
    );
    final installer = installerFor(service);
    final release = _windowsRelease('Jellybris-Windows-x64.zip');

    await expectLater(
      installer.install(release),
      throwsA(isA<UpdateException>().having(
        (e) => e.message,
        'message',
        contains('unsafe path'),
      )),
    );
    final evilCandidates = tempDir
        .listSync(recursive: true)
        .where((e) => p.basename(e.path) == 'evil.exe')
        .toList();
    expect(evilCandidates, isEmpty);
  });
}

Future<String> _sha256Bytes(Uint8List bytes) async {
  final file = await Directory.systemTemp.createTemp('jb_sha_tmp');
  try {
    final f = File(p.join(file.path, 'tmp.zip'));
    await f.writeAsBytes(bytes);
    return sha256OfFile(f);
  } finally {
    try {
      if (await file.exists()) await file.delete(recursive: true);
    } catch (_) {}
  }
}
