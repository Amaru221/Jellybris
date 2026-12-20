import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('active EPUB reader exposes bookmark creation and bookmark panel', () {
    final source =
        File('lib/screens/readingScreens/epubReader.dart').readAsStringSync();
    expect(source, contains("Key('epubBookmarkButton')"));
    expect(source, contains('_toggleBookmark()'));
    expect(source, contains('_currentBookmarkCfi'));
    expect(source, contains('AnnotationKind.bookmark'));
    expect(source, contains('LogicalKeyboardKey.keyB'));
    expect(source, contains('bookmarkAdded'));
    expect(source, contains('bookmarkRemoved'));
    expect(source, contains('format: \'epub\''));
    expect(source, contains('window.JellybrisReader.goTo'));
  });

  test('EPUB reader script renders and removes bookmark marks', () {
    final js = File('assets/epub_reader/reader.js').readAsStringSync();
    expect(js, contains("annotation.kind === 'bookmark'"));
    expect(js, contains("rendition.annotations.add('mark'"));
    expect(js, contains('rendition.annotations.remove(meta.cfi, meta.type)'));
    expect(js, contains('a[ref="epubjs-mk"]'));
    expect(js, contains("key === 'b' || key === 'B'"));
    expect(js, isNot(contains('annotationCfi')));
  });
}
