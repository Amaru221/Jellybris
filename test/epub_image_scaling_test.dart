import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EPUB reader image sizing', () {
    late String readerJs;

    setUpAll(() {
      readerJs = File('assets/epub_reader/reader.js').readAsStringSync();
    });

    test('standalone SVG covers use intrinsic size and keep aspect ratio', () {
      expect(readerJs, contains("el.setAttribute('width', String(size.width))"));
      expect(readerJs, contains("el.setAttribute('height', String(size.height))"));
      expect(readerJs,
          contains("el.setAttribute('preserveAspectRatio', 'xMidYMid meet')"));
      expect(
        readerJs,
        contains('svg[data-jb-standalone] { width: auto !important; '
            'height: auto !important; max-width: 100% !important; '
            'max-height: 100vh !important; }'),
      );
      expect(readerJs, contains('function svgIntrinsicSize(svg)'));
      expect(readerJs, contains('getAttribute(\'viewBox\')'));
    });

    test('images are never stretched beyond their natural width', () {
      expect(readerJs, contains('el.naturalWidth'));
      expect(readerJs, contains("el.style.setProperty('width', 'auto', 'important')"));
      expect(readerJs,
          contains('img { max-width: 100% !important; height: auto !important; max-height: 100vh !important; }'));
      expect(readerJs,
          contains('img[data-jb-standalone], svg[data-jb-standalone] { display: block !important;'));
    });
  });
}
