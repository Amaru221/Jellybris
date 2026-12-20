// Reader settings synchronized as Client Data Blobs (E7-T5).
//
// Settings live in SharedPreferences on every device and are mirrored to the
// Jellybris plugin: global preferences under a reserved global item id and
// optional per-book snapshots under the real book item id.

import 'dart:convert';

import 'package:jellybris/utils/epub_font_options.dart';
import 'package:jellybris/utils/epub_page_layout.dart';
import 'package:jellybris/utils/epub_reader_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reserved GUID also allowed by the plugin BlobsController without requiring
/// a library item with that id.
const String readerSettingsGlobalItemId =
    '6a8a7f1e-4b1c-4c3c-9a3a-6a8a7f1e4b1c';

const int readerSettingsSchemaVersion = 1;
const String readerSettingsUpdatedAtPreference = 'readerSettingsUpdatedAt';
const String readerSettingsDirtyPreference = 'readerSettingsDirty';
const String readerSettingsLastSyncedAtPreference =
    'readerSettingsLastSyncedAt';
const String readingDirectionPreference = 'readingDirection';
const String audioPlaybackSpeedPreference = 'audioPlaybackSpeed';
const String audioVolumePreference = 'audioVolume';
const String readerBookSettingsKeyPrefix = 'readerBookSettings:';

const List<String> readerSettingsKeys = <String>[
  readingDirectionPreference,
  epubFontPreference,
  epubFontScalePreference,
  epubPageLayoutPreference,
  epubReaderBackgroundPreference,
  epubReaderForegroundPreference,
  audioPlaybackSpeedPreference,
];

String normalizeReadingDirection(Object? value) {
  final text = value?.toString().trim().toUpperCase() ?? '';
  if (text == 'LTR' || text == 'RTL' || text == 'VERTICAL') return text;
  return 'LTR';
}

String normalizeEpubFontFamily(Object? value) {
  final id = value?.toString().trim() ?? '';
  for (final option in epubFontOptions) {
    if (option.id == id) return option.id;
  }
  return epubDefaultFontId;
}

String normalizeEpubPageLayout(Object? value) =>
    epubPageLayoutValue(parseEpubPageLayout(value?.toString()));

double normalizeAudioPlaybackSpeed(Object? value) {
  final raw = value is num ? value.toDouble() : double.tryParse('$value');
  final speed = raw == null || raw.isNaN || raw.isInfinite ? 1.0 : raw;
  return (speed.clamp(0.5, 3.0) * 100).round() / 100;
}

int? _normalizeColor(Object? value) {
  if (value is int) return value & 0xFFFFFFFF;
  if (value is num) return value.toInt() & 0xFFFFFFFF;
  return null;
}

class ReaderSettings {
  final String readingDirection;
  final String epubFontFamily;
  final int epubFontScale;
  final String epubPageLayout;
  final int? background;
  final int? foreground;
  final double audioPlaybackSpeed;

  const ReaderSettings({
    this.readingDirection = 'LTR',
    this.epubFontFamily = epubDefaultFontId,
    this.epubFontScale = epubDefaultFontScale,
    this.epubPageLayout = epubPageLayoutSingleValue,
    this.background,
    this.foreground,
    this.audioPlaybackSpeed = 1.0,
  });

  factory ReaderSettings.fromPreferences(SharedPreferences prefs) {
    final background = prefs.getInt(epubReaderBackgroundPreference);
    final foreground = prefs.getInt(epubReaderForegroundPreference);
    final hasColors = background != null && foreground != null;
    final speedRaw = prefs.get(audioPlaybackSpeedPreference);
    return ReaderSettings(
      readingDirection: normalizeReadingDirection(
        prefs.getString(readingDirectionPreference),
      ),
      epubFontFamily: normalizeEpubFontFamily(
        prefs.getString(epubFontPreference),
      ),
      epubFontScale: clampEpubFontScale(
        prefs.getInt(epubFontScalePreference) ?? epubDefaultFontScale,
      ),
      epubPageLayout: normalizeEpubPageLayout(
        prefs.getString(epubPageLayoutPreference),
      ),
      background: hasColors ? _normalizeColor(background) : null,
      foreground: hasColors ? _normalizeColor(foreground) : null,
      audioPlaybackSpeed: normalizeAudioPlaybackSpeed(speedRaw),
    );
  }

  factory ReaderSettings.fromJson(Map<String, dynamic> json) {
    final background = _normalizeColor(json[epubReaderBackgroundPreference]);
    final foreground = _normalizeColor(json[epubReaderForegroundPreference]);
    final hasColors = background != null && foreground != null;
    return ReaderSettings(
      readingDirection:
          normalizeReadingDirection(json[readingDirectionPreference]),
      epubFontFamily: normalizeEpubFontFamily(json[epubFontPreference]),
      epubFontScale: clampEpubFontScale(
        (json[epubFontScalePreference] as num?)?.toInt() ??
            epubDefaultFontScale,
      ),
      epubPageLayout: normalizeEpubPageLayout(json[epubPageLayoutPreference]),
      background: hasColors ? background : null,
      foreground: hasColors ? foreground : null,
      audioPlaybackSpeed:
          normalizeAudioPlaybackSpeed(json[audioPlaybackSpeedPreference]),
    );
  }

  static bool hasStoredPreferences(SharedPreferences prefs) {
    for (final key in readerSettingsKeys) {
      if (prefs.containsKey(key)) return true;
    }
    return false;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        readingDirectionPreference: readingDirection,
        epubFontPreference: epubFontFamily,
        epubFontScalePreference: epubFontScale,
        epubPageLayoutPreference: epubPageLayout,
        epubReaderBackgroundPreference: background,
        epubReaderForegroundPreference: foreground,
        audioPlaybackSpeedPreference: audioPlaybackSpeed,
      };

  Map<String, dynamic> toBlobPayload({
    required DateTime updatedAt,
    String scope = 'global',
    String? bookId,
  }) =>
      <String, dynamic>{
        'schemaVersion': readerSettingsSchemaVersion,
        'kind': 'reader-settings',
        'scope': scope,
        if (bookId != null) 'bookId': bookId,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'settings': toJson(),
      };

  Future<void> applyToPreferences(SharedPreferences prefs) async {
    await prefs.setString(readingDirectionPreference, readingDirection);
    await prefs.setString(epubFontPreference, epubFontFamily);
    await prefs.setInt(epubFontScalePreference, epubFontScale);
    await prefs.setString(epubPageLayoutPreference, epubPageLayout);
    if (background != null && foreground != null) {
      await prefs.setInt(epubReaderBackgroundPreference, background!);
      await prefs.setInt(epubReaderForegroundPreference, foreground!);
    } else {
      await prefs.remove(epubReaderBackgroundPreference);
      await prefs.remove(epubReaderForegroundPreference);
    }
    await prefs.setDouble(audioPlaybackSpeedPreference, audioPlaybackSpeed);
  }

  EpubReaderColors get readerColors => background != null && foreground != null
      ? EpubReaderColors(background: background, foreground: foreground)
      : const EpubReaderColors.followApp();

  ReaderSettings copyWith({
    String? readingDirection,
    String? epubFontFamily,
    int? epubFontScale,
    String? epubPageLayout,
    int? background,
    int? foreground,
    bool clearColors = false,
    double? audioPlaybackSpeed,
  }) {
    return ReaderSettings(
      readingDirection: readingDirection ?? this.readingDirection,
      epubFontFamily: epubFontFamily ?? this.epubFontFamily,
      epubFontScale: epubFontScale ?? this.epubFontScale,
      epubPageLayout: epubPageLayout ?? this.epubPageLayout,
      background: clearColors ? null : background ?? this.background,
      foreground: clearColors ? null : foreground ?? this.foreground,
      audioPlaybackSpeed: audioPlaybackSpeed ?? this.audioPlaybackSpeed,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReaderSettings &&
      readingDirection == other.readingDirection &&
      epubFontFamily == other.epubFontFamily &&
      epubFontScale == other.epubFontScale &&
      epubPageLayout == other.epubPageLayout &&
      background == other.background &&
      foreground == other.foreground &&
      (audioPlaybackSpeed - other.audioPlaybackSpeed).abs() < 1e-9;

  @override
  int get hashCode => Object.hash(
        readingDirection,
        epubFontFamily,
        epubFontScale,
        epubPageLayout,
        background,
        foreground,
        audioPlaybackSpeed,
      );
}

class ReaderBookSettingsRecord {
  final String itemId;
  final ReaderSettings settings;
  final DateTime updatedAt;
  final bool dirty;

  const ReaderBookSettingsRecord({
    required this.itemId,
    required this.settings,
    required this.updatedAt,
    this.dirty = false,
  });

  static String storageKey(String itemId) =>
      '$readerBookSettingsKeyPrefix$itemId';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'schemaVersion': readerSettingsSchemaVersion,
        'bookId': itemId,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'dirty': dirty,
        'settings': settings.toJson(),
      };

  String encode() => jsonEncode(toJson());

  static ReaderBookSettingsRecord? fromEncoded(String itemId, String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = decoded.map((key, value) => MapEntry(key.toString(), value));
      final updatedRaw = map['updatedAt'];
      final updatedAt =
          updatedRaw is String ? DateTime.tryParse(updatedRaw)?.toUtc() : null;
      final settingsRaw = map['settings'];
      final settings = settingsRaw is Map
          ? ReaderSettings.fromJson(
              settingsRaw.map((key, value) => MapEntry(key.toString(), value)),
            )
          : const ReaderSettings();
      return ReaderBookSettingsRecord(
        itemId: itemId,
        settings: settings,
        updatedAt: updatedAt ?? DateTime.utc(1970),
        dirty: map['dirty'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  ReaderBookSettingsRecord copyWith({
    ReaderSettings? settings,
    DateTime? updatedAt,
    bool? dirty,
  }) =>
      ReaderBookSettingsRecord(
        itemId: itemId,
        settings: settings ?? this.settings,
        updatedAt: updatedAt ?? this.updatedAt,
        dirty: dirty ?? this.dirty,
      );
}
