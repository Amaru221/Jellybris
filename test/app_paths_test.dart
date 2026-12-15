import 'package:flutter_test/flutter_test.dart';
import 'package:jellybook/services/archive_extractor.dart';
import 'package:jellybook/utils/app_paths.dart';
import 'package:path/path.dart' as p;
import 'package:archive/archive.dart';
import 'dart:io';

void main() {
  group('sanitizeFileName', () {
    test('keeps Unicode and extension, replaces Windows-invalid characters', () {
      expect(sanitizeFileName('El Principito: edición especial?.epub'),
          'El Principito_ edición especial_.epub');
      expect(sanitizeFileName(r'C:\Users\me\Documents\My Book.PDF'),
          'My Book.PDF');
      expect(sanitizeFileName('/media/books/comic.cbz'), 'comic.cbz');
    });

    test('handles reserved and trailing-dot names', () {
      expect(sanitizeFileName('CON.txt'), '_CON.txt');
      expect(sanitizeFileName('book... '), 'book');
      expect(sanitizeFileName('...'), 'book');
    });

    test('truncates very long names but keeps the extension', () {
      final result = sanitizeFileName('${'a' * 300}.cbz');
      expect(result.length, lessThanOrEqualTo(120));
      expect(result.endsWith('.cbz'), isTrue);
    });
  });

  group('path helpers', () {
    test('remoteBaseName supports both separators', () {
      expect(remoteBaseName(r'D:\Media\Comics\My Comic.cbz'), 'My Comic.cbz');
      expect(remoteBaseName('/media/books/El Principito.epub'),
          'El Principito.epub');
    });

    test('fileExtension is lowercase and safe', () {
      expect(fileExtension('Book.EPUB'), 'epub');
      expect(fileExtension('noextension'), '');
      expect(fileExtension('.hidden'), '');
    });

    test('safeChildPath blocks zip-slip entries', () {
      final root = p.join(Directory.systemTemp.path, 'jb_root');
      expect(safeChildPath(root, 'chapter1/page1.jpg'), isNotNull);
      expect(safeChildPath(root, '../evil.txt'), isNull);
      expect(safeChildPath(root, 'a/../../evil.txt'), isNull);
      expect(safeChildPath(root, r'..\evil.txt'), isNull);
      expect(safeChildPath(root, '/etc/passwd'), isNull);
      expect(safeChildPath(root, r'C:\Windows\evil.dll'), isNull);
    });

    test('normalizeServerUrl adds a scheme and removes trailing slashes', () {
      expect(normalizeServerUrl('jellyfin.local:8096/'), 'http://jellyfin.local:8096');
      expect(normalizeServerUrl(' https://media.example.com/jf/// '),
          'https://media.example.com/jf');
      expect(normalizeServerUrl('http://127.0.0.1:8096'), 'http://127.0.0.1:8096');
    });

    test('compareNatural sorts pages numerically', () {
      final pages = ['page10.jpg', 'page2.jpg', 'page1.jpg', 'page20.jpg'];
      pages.sort(compareNatural);
      expect(pages, ['page1.jpg', 'page2.jpg', 'page10.jpg', 'page20.jpg']);
    });
  });

  group('ArchiveExtractor.extractZip', () {
    test('extracts files and skips zip-slip entries', () async {
      final tmp = await Directory.systemTemp.createTemp('jb_zip_test');
      addTearDown(() => tmp.delete(recursive: true));
      final zipFile = File(p.join(tmp.path, 'test.cbz'));
      final archive = Archive()
        ..addFile(ArchiveFile('chapter1/page1.jpg', 3, [1, 2, 3]))
        ..addFile(ArchiveFile('../outside.txt', 3, [4, 5, 6]));
      await zipFile.writeAsBytes(ZipEncoder().encode(archive)!);

      final out = p.join(tmp.path, 'out');
      await ArchiveExtractor.extractZip(zipFile.path, out);
      expect(File(p.join(out, 'chapter1', 'page1.jpg')).existsSync(), isTrue);
      expect(File(p.join(tmp.path, 'outside.txt')).existsSync(), isFalse);
    });
  });

  group('ArchiveExtractor.extractRar', () {
    test('extracts a CBR fixture with 7-Zip when available', () async {
      final fixture = File(p.join('test', 'fixtures', 'sample.cbr'));
      expect(fixture.existsSync(), isTrue);
      final tmp = await Directory.systemTemp.createTemp('jb_rar_test');
      addTearDown(() => tmp.delete(recursive: true));
      final out = p.join(tmp.path, 'out');
      try {
        await ArchiveExtractor.extractRar(fixture.path, out);
      } on ArchiveExtractionException catch (e) {
        // CI machines without the bundled Windows tool or 7-Zip/UnRAR skip.
        if (e.message.contains('No RAR extractor')) {
          markTestSkipped('No 7-Zip/UnRAR executable available on this machine');
          return;
        }
        rethrow;
      }
      expect(File(p.join(out, 'cbrpage1.jpg')).existsSync(), isTrue);
      expect(File(p.join(out, 'cbrpage2.jpg')).existsSync(), isTrue);
    });
  });
}
