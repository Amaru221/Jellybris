import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybook/l10n/app_localizations.dart';
import 'package:jellybook/models/entry.dart';
import 'package:jellybook/screens/readingScreens/epubReader.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;

  setUpAll(() async {
    // `flutter test` runs without the Windows plugin bundle, so Isar's native
    // DLL has to sit next to the working directory. Copy it from pub-cache.
    final localDll = File(p.join(Directory.current.path, 'isar.dll'));
    if (!localDll.existsSync() && Platform.isWindows) {
      final pubGit = Directory(p.join(
          Platform.environment['LOCALAPPDATA']!, 'Pub', 'Cache', 'git'));
      if (pubGit.existsSync()) {
        for (final dir in pubGit.listSync().whereType<Directory>()) {
          if (!p.basename(dir.path).startsWith('isar_flutter_libs')) continue;
          final dll = File(p.join(dir.path, 'windows', 'isar.dll'));
          if (dll.existsSync()) {
            await dll.copy(localDll.path);
            break;
          }
        }
      }
    }
    tempDir = await Directory.systemTemp.createTemp('jb_epub_test');
    isar = await Isar.open([EntrySchema], directory: tempDir.path);
    final epub = File(p.join('test', 'fixtures', 'sample.epub'));
    final entry = Entry(
      id: 'epub-test',
      title: 'El Principito',
      description: 'Test book',
      imagePath: 'asset',
      releaseDate: '1943',
      path: r'D:\Books\El_Principito.epub',
      url: 'http://127.0.0.1:8096',
      tags: const [],
      rating: 9.0,
      downloaded: true,
      folderPath: p.dirname(epub.absolute.path),
      filePath: epub.absolute.path,
      type: EntryType.book,
    );
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
  });

  tearDownAll(() {
    // Do not await Isar.close here: epub_view keeps async chapter work alive
    // until the test process exits, which can make close() wait forever.
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  testWidgets('EpubReader renders the EPUB content', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: const EpubReader(title: 'El Principito', comicId: 'epub-test'),
    ));

    // EPUB parsing does real file I/O, so give it real time inside runAsync.
    final chapter = find.textContaining('PROJECT GUTENBERG', findRichText: true);
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump(const Duration(milliseconds: 100));
      if (chapter.evaluate().isNotEmpty) break;
    }

    expect(tester.takeException(), isNull);
    expect(chapter, findsWidgets);

    // Let reader timers (restore-position delay, chapter callbacks) finish.
    await tester.pump(const Duration(seconds: 3));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(seconds: 1));
  });
}
