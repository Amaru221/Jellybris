# Third-party patched packages

## `connectivity_plus` 7.3.2

Vendored copy of `connectivity_plus` 7.3.2 (BSD-3-Clause, see
`third_party/connectivity_plus/LICENSE`), patched so it can be compiled with
Xcode 16.4 (the last Intel-compatible Xcode):

- `ios/connectivity_plus/Sources/connectivity_plus/PathMonitorConnectivityProvider.swift`
  and `macos/connectivity_plus/Sources/connectivity_plus/PathMonitorConnectivityProvider.swift`:
  the `NWPath.isUltraConstrained` / `ConnectivityType.satellite` check is wrapped
  in `#if compiler(>=6.2)` because that API only exists in the Apple SDK 26
  headers.

`pubspec.yaml` overrides `connectivity_plus` to this path. Remove the override
and this directory once the project builds with Xcode 26 or newer only.

## `device_info_plus` 13.3.0

Vendored copy of `device_info_plus` 13.3.0 (BSD-3-Clause, see
`third_party/device_info_plus/LICENSE`), patched so it can be compiled with
Xcode 16.4:

- `ios/device_info_plus/Sources/device_info_plus/FPPDeviceInfoPlusPlugin.m`:
  the `NSProcessInfo.isiOSAppOnVision` call is guarded with
  `#if defined(__IPHONE_26_1)` because that property only exists in the iOS
  26.1 SDK headers.

`pubspec.yaml` overrides `device_info_plus` to this path. Remove the override
and this directory once the project builds with Xcode 26 or newer only.

## `audioplayers_android` 5.3.0

Vendored copy of the Android implementation of `audioplayers` 6.8.1
(see `third_party/audioplayers_android/LICENSE`), patched for local playback on
Android:

- `android/src/main/kotlin/xyz/luan/audioplayers/source/UrlSource.kt`:
  local files are opened with a `FileInputStream` and passed to
  `MediaPlayer.setDataSource(FileDescriptor)` instead of a path string. This
  keeps playback working for files in the app-private shared download cache
  (fixes `MEDIA_ERROR_UNKNOWN {what:1} / MEDIA_ERROR_SYSTEM` on Android).

`pubspec.yaml` overrides `audioplayers_android` to this path. Remove the
override and directory once upstream supports file descriptors for local
sources.

## `flutter_inappwebview_android` 1.1.3

Vendored copy of the Android implementation of `flutter_inappwebview` 6.1.5
(Apache-2.0, see `flutter_inappwebview_android/LICENSE`), patched only to build
with Android Gradle Plugin 9.1+:

- `android/build.gradle`: `proguard-android.txt` → `proguard-android-optimize.txt`
  (`getDefaultProguardFile('proguard-android.txt')` is rejected by AGP 9).

`pubspec.yaml` overrides `flutter_inappwebview_android` to this path. Remove the
override and this directory when upstream publishes a release compatible with
AGP 9, or switch back to `flutter_inappwebview` 6.2.x once its Linux dependency
policy is compatible with the project (D-10).

## `flutter_tts` 4.2.5

Vendored copy of `flutter_tts` 4.2.5 (MIT, see `LICENSE`), used for the
text-to-speech player. Patched only for Android Gradle Plugin 9.1+ with
built-in Kotlin (`android.builtInKotlin=true` in `android/gradle.properties`):

- `android/build.gradle`: only applies `kotlin-android` and `kotlinOptions`
  when built-in Kotlin is disabled (same approach as `pdfx`), and registers
  `src/main/kotlin` as a source directory.

`pubspec.yaml` points the `flutter_tts` dependency at this path. Remove the
override and this directory once upstream supports AGP 9 built-in Kotlin.

## `jellybook_epub_view` 3.0.0

Vendored copy of `jellybook_epub_view` 3.0.0 (MIT, see `LICENSE`), used by the
legacy/fallback EPUB reader and on Linux (D-10). The original git submodule was
removed from the repository in E2-T7; this directory is now the source of the
package. Patched only for EPUB typography and rendering:

- `lib/src/data/text_fix.dart` + `lib/src/data/epub_cfi_reader.dart`:
  `protectEmDashesInDocument` inserts WORD JOINER (U+2060) next to em dashes
  touching non-space characters, so an opening dialogue dash (`—contesté`)
  cannot be left at the end of the previous line by UAX #14 line breaking.
  The WebView/Epub.js reader applies the same fix in
  `assets/epub_reader/reader.js` (mirror of `lib/utils/epub_text_fix.dart`).
  CFI generation and paragraph rendering both use the transformed document,
  so they stay consistent.
- `lib/src/ui/jellybook_epub_view.dart`:
  - Images inside chapters are resolved against the chapter file path and
    inlined from `EpubContent.Images` as base64 data URIs so `flutter_html`
    can render them offline (previously they were left as broken relative
    URLs). Missing/SVG images are dropped; the cover uses `EpubBook.CoverImage`.
  - Because the legacy renderer does not load the EPUB stylesheet, chapter
    headings (`h1`–`h6`) and image-only blocks are centered explicitly, and
    `<div>`-based paragraphs get a small vertical margin so consecutive
    paragraphs remain separated.

`pubspec.yaml` points the `jellybook_epub_view` dependency at this directory.
If upstream adopts the fix (or the legacy reader is retired), switch back to
the submodule and remove `third_party/jellybook_epub_view`.

## `epubx` 4.0.0

Vendored copy of `epubx` 4.0.0 (Apache-2.0, see `epubx/LICENSE`), patched for
`image` 4.x (required by `pdfrx`/`pdfrx_engine`, which also need `archive`
4.x; `dependency_overrides` in `pubspec.yaml` selects those majors):

- `lib/src/readers/book_cover_reader.dart`: wraps the cover bytes in
  `Uint8List.fromList(...)` before calling `images.decodeImage` (image 4
  requires `Uint8List`).
- `pubspec.yaml`: dependency constraints updated to `archive ^4.7.1` and
  `image ^4.13.1`.

`pubspec.yaml` overrides `epubx` to this path. Remove this directory and the
override once upstream publishes an `epubx` release compatible with
`archive 4`/`image 4`.
