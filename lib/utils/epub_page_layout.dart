// Page layout preference for the desktop EPUB reader (single horizontal page
// vs. double-page spread). Persisted in SharedPreferences.

enum EpubPageLayout { single, doublePage }

const String epubPageLayoutPreference = 'epubPageLayout';
const double epubCompactLayoutBreakpoint = 720;

/// Mobile devices and narrow windows use the compact top bar plus bottom
/// navigation bar instead of placing every action in the top AppBar.
bool useEpubBottomNavigation({
  required bool isDesktop,
  required double width,
}) =>
    !isDesktop || width < epubCompactLayoutBreakpoint;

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
