// Typography fix for EPUB dialogue dashes (mirrors
// lib/utils/epub_text_fix.dart in the Jellybris app).
//
// UAX #14 gives EM DASH (U+2014) a break opportunity before and after it, so
// an opening dialogue dash can be left at the end of the previous line.
// WORD JOINER (U+2060) between the dash and adjacent non-space characters
// forbids that break without changing the rendered text.

import 'package:html/dom.dart' as dom;

const String _wordJoiner = '\u2060';
const String _emDash = '\u2014';

bool _isSpace(String ch) => ch.trim().isEmpty;

String protectEmDashes(String text) {
  if (!text.contains(_emDash)) return text;
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (ch == _emDash) {
      final prev = i > 0 ? text[i - 1] : '';
      final next = i + 1 < text.length ? text[i + 1] : '';
      final needsBefore =
          prev.isNotEmpty && prev != _wordJoiner && !_isSpace(prev);
      final needsAfter =
          next.isNotEmpty && next != _wordJoiner && !_isSpace(next);
      if (needsBefore) buffer.write(_wordJoiner);
      buffer.write(ch);
      if (needsAfter) buffer.write(_wordJoiner);
    } else {
      buffer.write(ch);
    }
  }
  return buffer.toString();
}

const Set<String> _skippedTags = {
  'PRE',
  'CODE',
  'SCRIPT',
  'STYLE',
  'TEXTAREA',
  'SVG',
  'MATH',
};

void _visit(dom.Node node) {
  if (node is dom.Text) {
    final value = node.data;
    if (value.contains(_emDash)) {
      node.data = protectEmDashes(value);
    }
    return;
  }
  if (node is dom.Element) {
    final tag = node.localName?.toUpperCase();
    if (tag != null && _skippedTags.contains(tag)) return;
  }
  for (final child in node.nodes) {
    _visit(child);
  }
}

/// Protects every em dash in the text nodes of [document]'s body.
void protectEmDashesInDocument(dom.Document document) {
  final body = document.body;
  if (body == null) return;
  _visit(body);
}
