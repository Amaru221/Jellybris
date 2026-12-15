# Third-party notices

JellyBook for Windows is distributed under the MIT License (see `LICENSE.md`).
It is a Windows adaptation of JellyBook and bundles or depends on the following
open-source components. Their licenses remain in effect.

## JellyBook (upstream)

- Project: https://github.com/JellyBookOrg/JellyBook
- License: MIT
- Copyright: 2022 Kara Wilson and JellyBook contributors

## 7-Zip (bundled RAR/CBR extractor)

- Files bundled: `data/tools/7z.exe`, `data/tools/7z.dll`
- Project: https://www.7-zip.org/
- License: GNU LGPL-2.1-or-later, with the unRAR restriction.
- The full license text is included at `data/tools/7z-License.txt`.

7-Zip is used only as a standalone command-line extractor for RAR/CBR archives.
It is not linked into the JellyBook executable.

## Flutter and Dart

- Flutter SDK and engine: BSD-3-Clause
- Dart: BSD-3-Clause
- Project: https://flutter.dev/

## Notable Dart/Flutter packages

The complete dependency list and versions are in `pubspec.lock`. The in-app
**Settings → About → Licenses** page also lists the licenses shipped with the
Flutter application.

| Package | Purpose | License |
| --- | --- | --- |
| `tentacle` (submodule, Jellyfin OpenAPI client) | Jellyfin API | MIT |
| `jellybook_epub_view` (submodule) + `epubx` | EPUB parsing and rendering | MIT / Apache-2.0 |
| `pdfx` + PDFium | PDF rendering | MIT / BSD-3-Clause (PDFium) |
| `audioplayers` | Audiobook and read-along audio | MIT |
| `isar` (community fork) | Local database | Apache-2.0 |
| `dio` | HTTP client | MIT |
| `provider` | State management | MIT |
| `window_manager` / `nativeapi` | Desktop window control | MIT |
| `flutter_secure_storage` | Credential storage | BSD-3-Clause |
| `file_selector` | Native folder chooser | BSD-3-Clause |
| `image_picker` | Cover image picker | Apache-2.0 / BSD-3-Clause |
| `url_launcher` | Open links in the browser | BSD-3-Clause |
| `shared_preferences` | User preferences | BSD-3-Clause |
| `flutter_html`, `flutter_markdown_plus`, `markdown` | Rich text | MIT / BSD-3-Clause |
| `archive` | ZIP/CBZ extraction | MIT |
| `unrar_file` | RAR extraction on Android/iOS only | MIT |
| `sentry_flutter` | Optional crash reporting (opt-in) | MIT |
| `path`, `path_provider`, `package_info_plus`, `device_info_plus`, `connectivity_plus` | Platform utilities | BSD-3-Clause |
| `google_nav_bar`, `auto_size_text`, `like_button`, `flutter_star`, `fancy_shimmer_image`, `drop_cap_text`, `infinite_scroll_pagination`, `palette_generator_master`, `string_similarity`, `xml`, `intl`, `logger`, `provider` | UI/utility dependencies | MIT / BSD-3-Clause / Apache-2.0 |

## Test fixture

`test/fixtures/sample.epub` is *Alice's Adventures in Wonderland* by Lewis
Carroll, prepared by Project Gutenberg (https://www.gutenberg.org/ebooks/11).
The Project Gutenberg License applies to that file; it is used only as a test
fixture and is not part of the application UI.
