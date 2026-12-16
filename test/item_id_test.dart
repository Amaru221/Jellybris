import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/utils/item_id.dart';

void main() {
  group('canonicalItemId', () {
    test('expands compact 32-hex ids into canonical lowercase GUIDs', () {
      expect(
        canonicalItemId('674CC42D7D8C239714CCF21EF82CF83B'),
        '674cc42d-7d8c-2397-14cc-f21ef82cf83b',
      );
      expect(
        canonicalItemId('674cc42d-7d8c-2397-14cc-f21ef82cf83b'),
        '674cc42d-7d8c-2397-14cc-f21ef82cf83b',
      );
    });

    test('leaves non-GUID test/fake ids trimmed and unchanged', () {
      expect(canonicalItemId(' item-1 '), 'item-1');
      expect(canonicalItemId(''), '');
      expect(compactItemId('item-1'), 'item-1');
    });

    test('sameItemId matches both shapes', () {
      expect(
        sameItemId(
          '674cc42d7d8c239714ccf21ef82cf83b',
          '674cc42d-7d8c-2397-14cc-f21ef82cf83b',
        ),
        isTrue,
      );
      expect(sameItemId('item-1', 'item-2'), isFalse);
    });
  });

  test('resolution helper matches annotation title lookups on both forms', () {
    const compact = '674cc42d7d8c239714ccf21ef82cf83b';
    const dashed = '674cc42d-7d8c-2397-14cc-f21ef82cf83b';
    final annotation = BookAnnotation(
      id: 'a1',
      itemId: compact,
      userId: 'u1',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    expect(sameItemId(annotation.itemId, dashed), isTrue);
  });
}
