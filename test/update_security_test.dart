import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/update_archive_validator.dart';
import 'package:jellybris/services/update_service.dart';

Uint8List _zipWithEntries(Map<String, String> entries) {
  final archive = Archive();
  entries.forEach((name, content) {
    final bytes = content.codeUnits;
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

void main() {
  group('E10-T2 update package validation', () {
    test('rejects unsafe archive entry paths', () {
      expect(isSafeArchiveEntryPath('Jellybris/app.exe'), isTrue);
      expect(isSafeArchiveEntryPath('./data/tools/7z.exe'), isTrue);
      expect(isSafeArchiveEntryPath('../evil.exe'), isFalse);
      expect(isSafeArchiveEntryPath('data/../../evil.exe'), isFalse);
      expect(isSafeArchiveEntryPath('/etc/passwd'), isFalse);
      expect(isSafeArchiveEntryPath(r'C:\Windows\evil.dll'), isFalse);
      expect(isSafeArchiveEntryPath(r'..\evil.dll'), isFalse);
    });

    test('accepts a safe zip and rejects zip-slip entries', () async {
      final temp = await Directory.systemTemp.createTemp('jb_update_zip');
      addTearDown(() async {
        if (await temp.exists()) await temp.delete(recursive: true);
      });

      final safe = File('${temp.path}/safe.zip');
      await safe.writeAsBytes(_zipWithEntries({
        'Jellybris/jellybris.exe': 'exe',
        'Jellybris/data/tools/7z.exe': '7z',
      }));
      await expectLater(validateZipArchiveForUpdate(safe), completes);

      final unsafe = File('${temp.path}/unsafe.zip');
      await unsafe.writeAsBytes(_zipWithEntries({
        'Jellybris/jellybris.exe': 'exe',
        '../evil.exe': 'evil',
      }));
      await expectLater(
        validateZipArchiveForUpdate(unsafe),
        throwsA(isA<UpdateException>()),
      );
    });

    test('update service refuses insecure external http URLs', () async {
      final service = UpdateService(apiBaseUrl: 'http://example.com');
      await expectLater(
        service.fetchLatestRelease(),
        throwsA(isA<UpdateException>().having(
          (e) => e.message,
          'message',
          contains('insecure'),
        )),
      );

      final temp = await Directory.systemTemp.createTemp('jb_update_url');
      addTearDown(() async {
        if (await temp.exists()) await temp.delete(recursive: true);
      });
      await expectLater(
        service.downloadAsset(
          asset: const ReleaseAsset(
            name: 'app.zip',
            downloadUrl: 'http://example.com/app.zip',
          ),
          destination: temp,
        ),
        throwsA(isA<UpdateException>()),
      );
    });
  });

  group('E10-T3 download queue credential hygiene', () {
    test('never serializes Authorization or cookie headers', () {
      final task = DownloadTask(
        id: 'task-1',
        entryId: 'book-1',
        title: 'Book',
        url: 'https://jellyfin.local/Items/book-1/Download',
        headers: {
          'Authorization': 'MediaBrowser Token="secret"',
          'Cookie': 'session=secret',
          'Accept': '*/*',
        },
        libraryDir: '/tmp/lib',
        folderName: 'book',
        tempPath: '/tmp/book.part',
        fileName: 'book.epub',
        extension: 'epub',
        targetDir: '/tmp/lib/book',
      );
      final json = task.toJson();
      final headers = Map<String, String>.from(json['headers'] as Map);
      expect(headers.containsKey('Authorization'), isFalse);
      expect(headers.containsKey('Cookie'), isFalse);
      expect(headers['Accept'], '*/*');
      expect(json.toString(), isNot(contains('secret')));

      final restored = DownloadTask.fromJson({
        ...json,
        'headers': {
          'Authorization': 'MediaBrowser Token="legacy-secret"',
          'Accept': '*/*',
        },
      });
      expect(restored.headers.containsKey('Authorization'), isFalse);
      expect(restored.headers['Accept'], '*/*');
    });
  });
}
