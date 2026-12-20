// The purpose of this file is to fix up the rich text so it can be formatted
// properly. Descriptions coming from Jellyfin/ComicInfo may contain HTML with
// inline attributes, embedded <style> blocks or entities; those must be
// converted to plain Markdown so they never leak CSS or hardcoded colors into
// the reader UI.

String fixRichText(String text) {
  var result = text;

  // Drop embedded stylesheets, scripts and document metadata entirely. They
  // are not part of the description and can contain dark text colors that
  // clash with the app theme.
  result = result.replaceAll(
    RegExp(r'<style\b[^>]*>[\s\S]*?</style\s*>', caseSensitive: false),
    '',
  );
  result = result.replaceAll(
    RegExp(r'<script\b[^>]*>[\s\S]*?</script\s*>', caseSensitive: false),
    '',
  );
  result = result.replaceAll(
    RegExp(r'<head\b[^>]*>[\s\S]*?</head\s*>', caseSensitive: false),
    '',
  );
  result = result.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
  result = result.replaceAll(RegExp(r'<![^>]*>', caseSensitive: false), '');
  result = result.replaceAll(
    RegExp(r'</?(?:style|script|head|body|html|meta|link)\b[^>]*>',
        caseSensitive: false),
    '',
  );

  // Normalize block/line-break tags.
  result = result.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
  result = result.replaceAll(RegExp(r'<hr\s*/?>', caseSensitive: false), '\n');
  result =
      result.replaceAll(RegExp(r'<p\b[^>]*>', caseSensitive: false), '\n\n');
  result = result.replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '');
  result =
      result.replaceAll(RegExp(r'<div\b[^>]*>', caseSensitive: false), '\n');
  result = result.replaceAll(RegExp(r'</div\s*>', caseSensitive: false), '\n');
  result = result.replaceAll(
      RegExp(r'<(?:ul|ol)\b[^>]*>', caseSensitive: false), '\n');
  result =
      result.replaceAll(RegExp(r'</(?:ul|ol)\s*>', caseSensitive: false), '\n');
  result =
      result.replaceAll(RegExp(r'<li\b[^>]*>', caseSensitive: false), '\n * ');
  result = result.replaceAll(RegExp(r'</li\s*>', caseSensitive: false), '');
  result = result.replaceAll(
      RegExp(r'<blockquote\b[^>]*>', caseSensitive: false), '\n> ');
  result = result.replaceAll(
      RegExp(r'</blockquote\s*>', caseSensitive: false), '\n');
  result = result.replaceAll(
      RegExp(r'<h[1-6]\b[^>]*>', caseSensitive: false), '\n\n');
  result =
      result.replaceAll(RegExp(r'</h[1-6]\s*>', caseSensitive: false), '\n\n');

  // Inline formatting. Attributes such as style="color:#000" are ignored so
  // the app theme controls the final text color.
  result = result.replaceAll(
      RegExp(r'<(?:b|strong)\b[^>]*>', caseSensitive: false), '**');
  result = result.replaceAll(
      RegExp(r'</(?:b|strong)\s*>', caseSensitive: false), '**');
  result = result.replaceAll(
      RegExp(r'<(?:i|em)\b[^>]*>', caseSensitive: false), '*');
  result =
      result.replaceAll(RegExp(r'</(?:i|em)\s*>', caseSensitive: false), '*');
  result = result.replaceAll(RegExp(r'<u\b[^>]*>', caseSensitive: false), '__');
  result = result.replaceAll(RegExp(r'</u\s*>', caseSensitive: false), '__');
  result =
      result.replaceAll(RegExp(r'<code\b[^>]*>', caseSensitive: false), '`');
  result = result.replaceAll(RegExp(r'</code\s*>', caseSensitive: false), '`');
  result =
      result.replaceAll(RegExp(r'<pre\b[^>]*>', caseSensitive: false), '\n');
  result = result.replaceAll(RegExp(r'</pre\s*>', caseSensitive: false), '\n');
  result =
      result.replaceAll(RegExp(r'<sup\b[^>]*>', caseSensitive: false), '^(');
  result = result.replaceAll(RegExp(r'</sup\s*>', caseSensitive: false), ')');
  result =
      result.replaceAll(RegExp(r'<sub\b[^>]*>', caseSensitive: false), '_(');
  result = result.replaceAll(RegExp(r'</sub\s*>', caseSensitive: false), ')');

  // Any remaining tag (span, font, a, etc.) is stripped without attributes.
  result = result.replaceAll(RegExp(r'<[^>]+>'), '');

  // Decode the most common HTML entities so descriptions remain readable.
  result = result
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAllMapped(RegExp(r'&#(\d+);'), (match) {
    final code = int.tryParse(match.group(1) ?? '');
    if (code == null || code <= 0 || code > 0x10FFFF) return match.group(0)!;
    return String.fromCharCode(code);
  });

  // Normalize excessive blank lines left behind by stripped blocks.
  result = result.replaceAll(RegExp(r'[ \t]+\n'), '\n');
  result = result.replaceAll(RegExp(r'\n{3,}'), '\n\n');

  return result.trim();
}
