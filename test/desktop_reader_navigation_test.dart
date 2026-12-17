import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('desktop EPUB appbar exposes previous and next page arrows', () {
    final source =
        File('lib/screens/readingScreens/epubReader.dart').readAsStringSync();
    expect('epubPreviousPageButton'.allMatches(source).length, greaterThan(1));
    expect('epubNextPageButton'.allMatches(source).length, greaterThan(1));
    expect(source, contains('Página anterior'));
    expect(source, contains('Página siguiente'));
  });

  test('EPUB reader turns pages with the mouse wheel', () {
    final js = File('assets/epub_reader/reader.js').readAsStringSync();
    expect(js, contains('function handleWheelPaging'));
    expect(js, contains('function attachWheelPaging'));
    expect(js, contains("addEventListener('wheel'"));
    expect(js, contains('passive: false'));
    expect(js, contains('attachWheelPaging(doc)'));
    expect(js, contains('event.preventDefault()'));
  });

  test('PDF and comic readers handle mouse wheel page turning', () {
    final pdf =
        File('lib/screens/readingScreens/pdfReader.dart').readAsStringSync();
    expect(pdf, contains('_lastWheelTurnAt'));
    expect(pdf, contains('if (_isVertical || _dialogOpen || _hasSelection)'));
    expect(pdf, contains('_next();'));
    expect(pdf, contains('_previous();'));

    final cbz =
        File('lib/screens/readingScreens/cbrCbzReader.dart').readAsStringSync();
    expect(cbz, contains('_lastWheelTurnAt'));
    expect(cbz, contains('void _onPointerSignal(PointerSignalEvent event)'));
    expect(cbz, contains('PointerScrollEvent'));
    expect(cbz, contains('onPointerSignal: _onPointerSignal'));
  });
}
