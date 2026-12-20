import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/readingScreens/legacyEpubReader.dart';
import 'package:path/path.dart' as p;

import 'test_bootstrap.dart';

Uint8List _buildTestEpub(List<int> imageBytes) {
  final archive = Archive();
  void add(String name, String text) {
    final bytes = Uint8List.fromList(text.codeUnits);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('mimetype', 'application/epub+zip');
  add('META-INF/container.xml', '''<?xml version="1.0" encoding="utf-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''');
  add('OEBPS/content.opf', '''<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Test Book</dc:title>
    <dc:language>en</dc:language>
    <dc:identifier id="id">jellybris-test</dc:identifier>
  </metadata>
  <manifest>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="ch1" href="Text/chapter1.xhtml" media-type="application/xhtml+xml"/>
    <item id="img1" href="images/picture.png" media-type="image/png"/>
  </manifest>
  <spine toc="ncx"><itemref idref="ch1"/></spine>
</package>''');
  add('OEBPS/toc.ncx', '''<?xml version="1.0" encoding="utf-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <head><meta name="dtb:uid" content="jellybris-test"/></head>
  <docTitle><text>Test Book</text></docTitle>
  <navMap>
    <navPoint id="n1" playOrder="1">
      <navLabel><text>Chapter Title</text></navLabel>
      <content src="Text/chapter1.xhtml"/>
    </navPoint>
  </navMap>
</ncx>''');
  add('OEBPS/Text/chapter1.xhtml', '''<?xml version="1.0" encoding="utf-8"?>
<html xmlns="http://www.w3.org/1999/xhtml">
<head><title>Chapter</title></head>
<body>
  <h1>Chapter Title</h1>
  <div>First paragraph with enough words to be wrapped by the reader at a normal width.</div>
  <div><img src="../images/picture.png" alt="Picture"/></div>
</body>
</html>''');
  archive.addFile(
      ArchiveFile('OEBPS/images/picture.png', imageBytes.length, imageBytes));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Isar isar;

  setUpAll(() async {
    await ensureIsarNativeLibrary();
    tempDir = await Directory.systemTemp.createTemp('jb_legacy_format_test');
    final imageBytes = await File(p.join('assets', 'images', 'logo_192.png'))
        .readAsBytes();
    final epubFile = File(p.join(tempDir.path, 'format.epub'));
    await epubFile.writeAsBytes(_buildTestEpub(imageBytes), flush: true);

    isar = await Isar.open([EntrySchema, BookAnnotationSchema], directory: tempDir.path);
    final entry = Entry(
      id: 'format-test',
      title: 'Format Test',
      description: 'Test book',
      imagePath: 'asset',
      releaseDate: '2026',
      path: 'format.epub',
      url: 'http://127.0.0.1:8096',
      tags: const [],
      rating: 8.0,
      downloaded: true,
      folderPath: tempDir.path,
      filePath: epubFile.path,
      type: EntryType.book,
    );
    await isar.writeTxn(() async {
      await isar.entrys.put(entry);
    });
  });

  tearDownAll(() {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  testWidgets(
      'legacy reader centers headings and renders EPUB images centered',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: const LegacyEpubReader(
          title: 'Format Test', comicId: 'format-test'),
    ));

    final heading = find.textContaining('Chapter Title', findRichText: true);
    final paragraph = find.textContaining('First paragraph',
        findRichText: true);
    for (int i = 0; i < 24; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump(const Duration(milliseconds: 100));
      if (heading.evaluate().isNotEmpty &&
          paragraph.evaluate().isNotEmpty &&
          find.byType(Image).evaluate().isNotEmpty) {
        break;
      }
    }

    expect(tester.takeException(), isNull);
    expect(heading, findsWidgets);
    expect(paragraph, findsWidgets);

    final richTexts = tester.widgetList<RichText>(find.byType(RichText)).toList();
    final centeredHeading = richTexts.where(
      (rt) =>
          rt.text.toPlainText().contains('Chapter Title') &&
          rt.textAlign == TextAlign.center,
    );
    expect(centeredHeading, isNotEmpty,
        reason: 'The EPUB heading must be rendered centered');

    final paragraphRich = richTexts.firstWhere(
      (rt) => rt.text.toPlainText().contains('First paragraph'),
      orElse: () => throw StateError('Paragraph RichText not found'),
    );
    expect(paragraphRich.textAlign, isNot(TextAlign.center));

    // The only Image in the reader is the EPUB illustration (no cover
    // metadata in this fixture): it must be present and centered.
    final images = find.byType(Image);
    expect(images, findsOneWidget);
    final center = tester.getCenter(images);
    expect(center.dx, closeTo(500, 12));
    final size = tester.getSize(images);
    expect(size.width, lessThanOrEqualTo(800));

    // Let reader timers (restore-position delay, chapter callbacks) finish.
    await tester.pump(const Duration(seconds: 3));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(seconds: 1));
  });
}
