// Typography fix for EPUB dialogue dashes.
//
// Unicode line breaking (UAX #14) gives EM DASH (U+2014, class B) a break
// opportunity both before and after it. Spanish dialogue uses the em dash as
// an opening/closing quotation mark ("—contesté yo"), so engines can leave
// the dash at the end of the previous line while the sentence it introduces
// starts on the next line.
//
// Inserting WORD JOINER (U+2060) between an em dash and an adjacent non-space
// character forbids that break (UAX #14 rule LB11) without changing the
// rendered text. Breaks at surrounding spaces remain possible, so the dash
// and the word it belongs to move to the next line together.

const String kWordJoiner = '\u2060';
const String kEmDash = '\u2014';

bool _isSpace(String ch) => ch.trim().isEmpty;

/// Returns [text] with WORD JOINER characters next to every em dash that
/// touches a non-space character. Idempotent.
String protectDialogueDashes(String text) {
  if (!text.contains(kEmDash)) return text;
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (ch == kEmDash) {
      final prev = i > 0 ? text[i - 1] : '';
      final next = i + 1 < text.length ? text[i + 1] : '';
      final needsBefore =
          prev.isNotEmpty && prev != kWordJoiner && !_isSpace(prev);
      final needsAfter =
          next.isNotEmpty && next != kWordJoiner && !_isSpace(next);
      if (needsBefore) buffer.write(kWordJoiner);
      buffer.write(ch);
      if (needsAfter) buffer.write(kWordJoiner);
    } else {
      buffer.write(ch);
    }
  }
  return buffer.toString();
}

/// Removes WORD JOINER characters inserted by [protectDialogueDashes] before
/// showing, saving or copying text.
String stripWordJoiners(String text) {
  if (!text.contains(kWordJoiner)) return text;
  return text.replaceAll(kWordJoiner, '');
}
