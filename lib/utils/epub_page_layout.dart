// Page layout preference for the desktop EPUB reader (single horizontal page
// vs. double-page spread). Persisted in SharedPreferences.

enum EpubPageLayout { single, doublePage }

const String epubPageLayoutPreference = 'epubPageLayout';
const String epubPageLayoutSingleValue = 'single';
const String epubPageLayoutDoubleValue = 'double';

EpubPageLayout parseEpubPageLayout(String? value) {
  return value == epubPageLayoutDoubleValue
      ? EpubPageLayout.doublePage
      : EpubPageLayout.single;
}

String epubPageLayoutValue(EpubPageLayout layout) {
  return layout == EpubPageLayout.doublePage
      ? epubPageLayoutDoubleValue
      : epubPageLayoutSingleValue;
}
