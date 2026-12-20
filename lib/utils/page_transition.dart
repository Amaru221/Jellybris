// Reader page transition configuration (Level 1: disabled / slide / 3D turn).
//
// The preference is read by the paged readers (CBZ/CBR, PDF and EPUB) and can
// be changed in Settings. Animations are skipped when the platform/accessibility
// requests reduced motion (`MediaQuery.disableAnimations`).

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String pageTransitionPreference = 'pageTransitionMode';

enum PageTransitionMode {
  disabled,
  slide,
  pageTurn,
}

PageTransitionMode parsePageTransitionMode(Object? value) {
  final text = value?.toString().trim().toLowerCase() ?? '';
  switch (text) {
    case 'disabled':
    case 'off':
    case 'none':
      return PageTransitionMode.disabled;
    case 'slide':
      return PageTransitionMode.slide;
    case 'turn':
    case 'pageturn':
    case 'page_turn':
    case '3d':
      return PageTransitionMode.pageTurn;
  }
  return PageTransitionMode.pageTurn;
}

String pageTransitionModeValue(PageTransitionMode mode) {
  switch (mode) {
    case PageTransitionMode.disabled:
      return 'disabled';
    case PageTransitionMode.slide:
      return 'slide';
    case PageTransitionMode.pageTurn:
      return 'turn';
  }
}

Future<PageTransitionMode> loadPageTransitionMode(
  SharedPreferences prefs,
) async {
  return parsePageTransitionMode(prefs.getString(pageTransitionPreference));
}

Future<void> savePageTransitionMode(
  SharedPreferences prefs,
  PageTransitionMode mode,
) async {
  await prefs.setString(
    pageTransitionPreference,
    pageTransitionModeValue(mode),
  );
}

/// Keeps the page turn cheap and readable. TTS-driven page changes use the
/// shorter duration so they do not delay the sentence highlight.
Duration pageTransitionDuration(
  PageTransitionMode mode, {
  bool fast = false,
}) {
  switch (mode) {
    case PageTransitionMode.disabled:
      return Duration.zero;
    case PageTransitionMode.slide:
      return Duration(milliseconds: fast ? 110 : 200);
    case PageTransitionMode.pageTurn:
      return Duration(milliseconds: fast ? 120 : 220);
  }
}

/// A double-page spread is not one physical leaf, so for 3D mode it falls back
/// to a simple slide instead of animating the whole spread as a single page.
PageTransitionMode effectivePageTransitionMode(
  PageTransitionMode mode, {
  bool doublePage = false,
}) {
  if (doublePage && mode == PageTransitionMode.pageTurn) {
    return PageTransitionMode.slide;
  }
  return mode;
}

bool shouldReducePageMotion(BuildContext context) {
  return MediaQuery.maybeOf(context)?.disableAnimations ?? false;
}
