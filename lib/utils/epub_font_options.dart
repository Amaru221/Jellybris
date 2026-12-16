// User-selectable fonts for EPUB reading. "Fuente del libro" leaves the
// publisher's CSS/fonts untouched; the other options override the content
// font in both the Epub.js reader and the classic fallback reader.

class EpubFontOption {
  final String id;
  final String label;
  final List<String> families;
  final String? genericFamily;

  const EpubFontOption({
    required this.id,
    required this.label,
    this.families = const [],
    this.genericFamily,
  });

  bool get isBookDefault => families.isEmpty;

  String? get cssStack {
    if (isBookDefault) return null;
    final quoted = families.map((family) => '"$family"').join(', ');
    return genericFamily == null ? quoted : '$quoted, $genericFamily';
  }

  String? get previewFamily => isBookDefault ? null : families.first;

  List<String> get fallbackFamilies =>
      isBookDefault ? const [] : families.skip(1).toList();
}

const String epubFontPreference = 'epubFontFamily';
const String epubFontScalePreference = 'epubFontScale';
const String epubDefaultFontId = 'book';
const int epubDefaultFontScale = 100;
const int epubMinFontScale = 70;
const int epubMaxFontScale = 200;
const int epubFontScaleStep = 10;

int clampEpubFontScale(int value) =>
    value.clamp(epubMinFontScale, epubMaxFontScale).toInt();

int nextEpubFontScale(int current, int delta) =>
    clampEpubFontScale(current + delta);

const List<EpubFontOption> epubFontOptions = [
  EpubFontOption(
    id: epubDefaultFontId,
    label: 'Fuente del libro',
  ),
  EpubFontOption(
    id: 'georgia',
    label: 'Georgia',
    families: [
      'Georgia',
      'Times New Roman',
      'Liberation Serif',
      'DejaVu Serif',
    ],
    genericFamily: 'serif',
  ),
  EpubFontOption(
    id: 'times',
    label: 'Times New Roman',
    families: [
      'Times New Roman',
      'Times',
      'Liberation Serif',
      'DejaVu Serif',
    ],
    genericFamily: 'serif',
  ),
  EpubFontOption(
    id: 'arial',
    label: 'Arial',
    families: [
      'Arial',
      'Helvetica',
      'Liberation Sans',
      'DejaVu Sans',
    ],
    genericFamily: 'sans-serif',
  ),
  EpubFontOption(
    id: 'verdana',
    label: 'Verdana',
    families: ['Verdana', 'Geneva', 'DejaVu Sans'],
    genericFamily: 'sans-serif',
  ),
  EpubFontOption(
    id: 'trebuchet',
    label: 'Trebuchet MS',
    families: ['Trebuchet MS', 'Segoe UI', 'Tahoma', 'DejaVu Sans'],
    genericFamily: 'sans-serif',
  ),
  EpubFontOption(
    id: 'courier',
    label: 'Courier New',
    families: [
      'Courier New',
      'Consolas',
      'Liberation Mono',
      'DejaVu Sans Mono',
    ],
    genericFamily: 'monospace',
  ),
];

EpubFontOption epubFontOptionById(String? id) {
  for (final option in epubFontOptions) {
    if (option.id == id) return option;
  }
  return epubFontOptions.first;
}
