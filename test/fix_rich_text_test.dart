import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/providers/fixRichText.dart';

void main() {
  test('strips embedded CSS, scripts and inline style attributes', () {
    const input = '''
<style>
  .desc { color: #000; background: #fff; }
</style>
<script>alert('x')</script>
<p style="color:#000">Un <strong style="color:black">libro</strong> oscuro.</p>
''';
    final result = fixRichText(input);
    expect(result, isNot(contains('<style')));
    expect(result, isNot(contains('color:')));
    expect(result, isNot(contains('alert')));
    expect(result, isNot(contains('style=')));
    expect(result, contains('Un **libro** oscuro.'));
  });

  test('converts common HTML formatting and entities to Markdown', () {
    const input =
        '<b>Negrita</b> &amp; <i>cursiva</i><br>Línea&nbsp;dos &lt;ok&gt;';
    final result = fixRichText(input);
    expect(result, contains('**Negrita** & *cursiva*'));
    expect(result, contains('Línea dos <ok>'));
  });

  test('does not break plain Markdown descriptions', () {
    const input = 'Una novela de prueba con **markdown**.';
    expect(fixRichText(input), input);
  });
}
