# Third-party notices — Jellybris

Jellybris is a native Windows adaptation of JellyBook, developed by
**Amaru221**, and is distributed under the MIT License (see `LICENSE.md`).

Original JellyBook copyright and license notice (preserved as required by the
MIT License):

> Copyright (c) 2022 Kara (JellyBook original)
>
> MIT License
>
> Permission is hereby granted, free of charge, to any person obtaining a copy
> of this software and associated documentation files (the "Software"), to deal
> in the Software without restriction, including without limitation the rights
> to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
> copies of the Software, and to permit persons to whom the Software is
> furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all
> copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
> IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
> FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
> LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
> OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
> SOFTWARE.

The complete MIT text for both the Jellybris adaptation and the original
JellyBook project is in `LICENSE.md`.

## JellyBook (upstream)

- Project: https://github.com/JellyBookOrg/JellyBook
- License: MIT
- Copyright: 2022 Kara and JellyBook contributors
- Jellybris is an independent Windows adaptation. The Jellybris name, icons and
  branding are original to the Jellybris project (Amaru221) and replace the
  original JellyBook branding in the Windows application.

## Git submodules

| Submodule | Purpose | Copyright | License |
| --- | --- | --- | --- |
| `submodules/jellybook_epub_view` | EPUB parsing and rendering | Copyright (c) 2019 RBC, Serge Shkurko | MIT (`submodules/jellybook_epub_view/LICENSE`) |
| `submodules/tentacle` | Jellyfin API client (OpenAPI) | Copyright (c) 2023 Kara | MIT (`submodules/tentacle/LICENSE`) |

Both submodule license texts are retained unmodified inside their respective
submodule directories and are included in the app's license page.

## 7-Zip (bundled RAR/CBR extractor)

- Windows files bundled: `data/tools/7z.exe`, `data/tools/7z.dll` (from `windows/tools/`).
- Linux file bundled: `data/tools/7zz` (from `linux/tools/7zz`, 7-Zip 26.06 x64).
- Project: https://www.7-zip.org/
- Copyright: Igor Pavlov
- License: GNU LGPL-2.1-or-later, with the unRAR restriction.
- Full license text: `windows/tools/7z-License.txt` / `linux/tools/7zz-License.txt`
  (copied to `data/tools/` in the packaged apps).

7-Zip is used only as a standalone command-line extractor for RAR/CBR archives.
It is not linked into the Jellybris executable.

## Flutter and Dart

- Flutter SDK and engine: BSD-3-Clause
- Dart: BSD-3-Clause
- Project: https://flutter.dev/

## Dart/Flutter packages

The complete dependency list and versions are in `pubspec.lock`. The in-app
**Settings → About → Licenses** page also lists the licenses shipped with the
Flutter application.

| Package | Purpose | License |
| --- | --- | --- |
| `tentacle` (submodule, Jellyfin OpenAPI client) | Jellyfin API | MIT |
| `jellybook_epub_view` (vendored 3.0.0 in `third_party/`, patched) + `epubx` (vendored 4.0.0 in `third_party/`, patched for image 4.x) | EPUB parsing and rendering (legacy/fallback reader) | MIT / Apache-2.0 |
| `flutter_inappwebview` (+ patched `flutter_inappwebview_android` 1.1.3 copy in `third_party/`) | WebView2/WebView host for Epub.js | Apache-2.0 |
| `epubjs` 0.3.93 (`assets/epub_reader/epub.min.js`) | EPUB rendering and CFI annotations | BSD-3-Clause |
| `jszip` 3.10.1 (`assets/epub_reader/jszip.min.js`) | EPUB container unzip for Epub.js | MIT (dual MIT/GPLv3, used under MIT) |
| `pdfrx` + PDFium | PDF rendering (zoom, search, text selection, highlights/notes) | MIT / BSD-3-Clause (PDFium) |
| `pdfx` + PDFium | Legacy PDF reader fallback | MIT / BSD-3-Clause (PDFium) |
| `audioplayers` | Audiobook and read-along audio | MIT |
| `isar` (community fork) | Local database | Apache-2.0 |
| `dio` | HTTP client (Jellyfin and GitHub Releases update checks) | MIT |
| `crypto` | SHA-256 verification of downloaded updates | BSD-3-Clause |
| `provider` | State management | MIT |
| `window_manager` / `nativeapi` | Desktop window control | MIT |
| `flutter_secure_storage` | Credential storage | BSD-3-Clause |
| `file_selector` | Native folder chooser | BSD-3-Clause |
| `image_picker` | Cover image picker | Apache-2.0 / BSD-3-Clause |
| `url_launcher` | Open links in the browser | BSD-3-Clause |
| `shared_preferences` | User preferences | BSD-3-Clause |
| `flutter_html`, `flutter_markdown_plus`, `markdown` | Rich text | MIT / BSD-3-Clause |
| `archive` | ZIP/CBZ extraction and PDF/epub dependencies | MIT |
| `unrar_file` | RAR extraction on Android/iOS only | MIT |
| `sentry_flutter` | Optional crash reporting (opt-in) | MIT |
| `path`, `path_provider`, `package_info_plus`, `device_info_plus`, `connectivity_plus` | Platform utilities | BSD-3-Clause |
| `google_nav_bar`, `auto_size_text`, `like_button`, `flutter_star`, `fancy_shimmer_image`, `drop_cap_text`, `infinite_scroll_pagination`, `palette_generator_master`, `string_similarity`, `xml`, `intl`, `logger` | UI/utility dependencies | MIT / BSD-3-Clause / Apache-2.0 |

## Test fixture

`test/fixtures/sample.epub` is *Alice's Adventures in Wonderland* by Lewis
Carroll, prepared by Project Gutenberg (https://www.gutenberg.org/ebooks/11).
The Project Gutenberg License applies to that file; it is used only as a test
fixture and is not part of the application UI.
