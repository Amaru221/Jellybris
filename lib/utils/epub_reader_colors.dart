// Reading color preferences and curated reader-friendly palettes. Colors are
// stored as 32-bit ARGB values. When both values are null the reader follows
// the application theme (light/dark/AMOLED) as before.

import 'package:shared_preferences/shared_preferences.dart';

const String epubReaderBackgroundPreference = 'epubReaderBackgroundColor';
const String epubReaderForegroundPreference = 'epubReaderTextColor';

class EpubReaderColors {
  final int? background;
  final int? foreground;

  const EpubReaderColors({this.background, this.foreground});

  const EpubReaderColors.followApp()
      : background = null,
        foreground = null;

  bool get isCustom => background != null && foreground != null;

  bool get followsApp => !isCustom;

  int effectiveBackground(bool isDark) =>
      background ?? (isDark ? 0xFF12141A : 0xFFFFFFFF);

  int effectiveForeground(bool isDark) =>
      foreground ?? (isDark ? 0xFFE8E8E8 : 0xFF1A1A1A);
}

class EpubColorSwatch {
  final String label;
  final int color;

  const EpubColorSwatch({required this.label, required this.color});
}

class EpubColorPreset {
  final String id;
  final String label;
  final int background;
  final int foreground;

  const EpubColorPreset({
    required this.id,
    required this.label,
    required this.background,
    required this.foreground,
  });
}

const List<EpubColorSwatch> epubBackgroundSwatches = [
  EpubColorSwatch(label: 'Blanco', color: 0xFFFFFFFF),
  EpubColorSwatch(label: 'Crema', color: 0xFFFAF3E0),
  EpubColorSwatch(label: 'Sepia', color: 0xFFF4ECD8),
  EpubColorSwatch(label: 'Papel', color: 0xFFEDE7D9),
  EpubColorSwatch(label: 'Menta', color: 0xFFE3F1EA),
  EpubColorSwatch(label: 'Verde salvia', color: 0xFFDCE8D5),
  EpubColorSwatch(label: 'Azul nube', color: 0xFFE3ECF5),
  EpubColorSwatch(label: 'Gris nube', color: 0xFFE3E5E8),
  EpubColorSwatch(label: 'Gris oscuro', color: 0xFF2F343A),
  EpubColorSwatch(label: 'Noche', color: 0xFF1C1F24),
  EpubColorSwatch(label: 'Sepia oscuro', color: 0xFF2B2118),
  EpubColorSwatch(label: 'Negro', color: 0xFF000000),
];

const List<EpubColorSwatch> epubTextSwatches = [
  EpubColorSwatch(label: 'Negro', color: 0xFF1A1A1A),
  EpubColorSwatch(label: 'Tinta', color: 0xFF2E2A24),
  EpubColorSwatch(label: 'Carbon', color: 0xFF232629),
  EpubColorSwatch(label: 'Gris oscuro', color: 0xFF3A3A3A),
  EpubColorSwatch(label: 'Sepia oscuro', color: 0xFF3B2F2F),
  EpubColorSwatch(label: 'Marron', color: 0xFF4A3828),
  EpubColorSwatch(label: 'Verde bosque', color: 0xFF1F2D22),
  EpubColorSwatch(label: 'Azul pizarra', color: 0xFF1F2A36),
  EpubColorSwatch(label: 'Blanco', color: 0xFFFFFFFF),
  EpubColorSwatch(label: 'Crema', color: 0xFFF5EBD8),
  EpubColorSwatch(label: 'Gris claro', color: 0xFFD8DEE9),
  EpubColorSwatch(label: 'Sepia claro', color: 0xFFE8D8BF),
  EpubColorSwatch(label: 'Gris azulado', color: 0xFFE6E6E6),
];

const List<EpubColorPreset> epubColorPresets = [
  EpubColorPreset(
    id: 'white',
    label: 'Blanco',
    background: 0xFFFFFFFF,
    foreground: 0xFF1A1A1A,
  ),
  EpubColorPreset(
    id: 'sepia',
    label: 'Sepia',
    background: 0xFFF4ECD8,
    foreground: 0xFF3B2F2F,
  ),
  EpubColorPreset(
    id: 'cream',
    label: 'Crema',
    background: 0xFFFAF3E0,
    foreground: 0xFF2E2A24,
  ),
  EpubColorPreset(
    id: 'paper',
    label: 'Papel',
    background: 0xFFEDE7D9,
    foreground: 0xFF232629,
  ),
  EpubColorPreset(
    id: 'sage',
    label: 'Verde salvia',
    background: 0xFFDCE8D5,
    foreground: 0xFF1F2D22,
  ),
  EpubColorPreset(
    id: 'sky',
    label: 'Azul nube',
    background: 0xFFE3ECF5,
    foreground: 0xFF1F2A36,
  ),
  EpubColorPreset(
    id: 'gray',
    label: 'Gris nube',
    background: 0xFFE3E5E8,
    foreground: 0xFF232629,
  ),
  EpubColorPreset(
    id: 'night',
    label: 'Noche',
    background: 0xFF1C1F24,
    foreground: 0xFFD8DEE9,
  ),
  EpubColorPreset(
    id: 'sepiaNight',
    label: 'Sepia oscuro',
    background: 0xFF2B2118,
    foreground: 0xFFE8D8BF,
  ),
  EpubColorPreset(
    id: 'oled',
    label: 'Negro',
    background: 0xFF000000,
    foreground: 0xFFE6E6E6,
  ),
];

int normalizeEpubColor(int value) => value & 0xFFFFFFFF;

/// Perceived brightness check used for the checkmark and link contrast.
bool isDarkEpubColor(int value) {
  final color = normalizeEpubColor(value);
  final r = (color >> 16) & 0xFF;
  final g = (color >> 8) & 0xFF;
  final b = color & 0xFF;
  final luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
  return luminance < 0.5;
}

EpubReaderColors loadEpubReaderColors(SharedPreferences prefs) {
  final background = prefs.getInt(epubReaderBackgroundPreference);
  final foreground = prefs.getInt(epubReaderForegroundPreference);
  if (background == null || foreground == null) {
    return const EpubReaderColors.followApp();
  }
  return EpubReaderColors(
    background: normalizeEpubColor(background),
    foreground: normalizeEpubColor(foreground),
  );
}

Future<void> saveEpubReaderColors(
  SharedPreferences prefs,
  EpubReaderColors colors,
) async {
  if (!colors.isCustom) {
    await prefs.remove(epubReaderBackgroundPreference);
    await prefs.remove(epubReaderForegroundPreference);
    return;
  }
  await prefs.setInt(
      epubReaderBackgroundPreference, normalizeEpubColor(colors.background!));
  await prefs.setInt(
      epubReaderForegroundPreference, normalizeEpubColor(colors.foreground!));
}
