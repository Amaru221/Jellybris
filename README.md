<p align="center">
  <img src="assets/images/logo_512.png" alt="Jellybris" width="140" />
</p>

# Jellybris

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE.md)
[![Version: 2.14.0+24](https://img.shields.io/badge/Version-2.14.0%2B24-blue.svg)](https://github.com/Amaru221/Jellybris/releases/tag/v2.14.0)

Native reader for Windows, macOS, Linux, Android, and iOS for books, comics, PDFs, and audiobooks from your **Jellyfin** server. Jellybris is an adaptation of [JellyBook](https://github.com/JellyBookOrg/JellyBook).

> **Author of Jellybris:** Amaru221  
> **Based on:** JellyBook (MIT). The original copyright notice and the full text of the MIT license are preserved in [`LICENSE.md`](LICENSE.md) and [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

## 📱 Platform availability

| Platform | Status | Artifact / notes |
| --- | --- | --- |
| **Windows 10/11 x64** | ✅ Available | `Jellybris-Setup-Windows-x64.exe` (standalone installer) and `Jellybris-Windows-x64.zip` (portable) |
| **Android** | ✅ Available | `Jellybris-Android.apk` (signed release) |
| **Linux x64** | ✅ Available | `Jellybris-Linux-x64.tar.gz` (portable) and `jellybris_2.14.0+24_amd64.deb` (Debian/Ubuntu) |
| **macOS (x64/Universal)** | ✅ Available | `Jellybris-macOS-x64.zip` (ad-hoc signed app; see the macOS notes below) |
| **iOS** | ✅ Available | `Jellybris-iOS-unsigned.ipa` (unsigned build; requires signing to install on device) |

---

## ✨ What's included

### Features

- Sign-in against Jellyfin (URL, username, and password) with remembered session.
- Library with collections and a grid of books, comics, and audiobooks.
- Cover-first book cards with book-spine styling, typographic fallbacks, responsive grids, and the same design inside collections.
- Favorites filter in the library with local-first synchronization through the Jellybris plugin.
- Synchronized **Continue Reading** shelf across devices: shows books started elsewhere with their progress and offers **Download** until available, then **Continue**/**Listen**.
- **Study mode (flashcards)**: build decks from highlights/notes, review with SM-2 spaced repetition, local statistics and JSON export/import.
- **Multi-user profiles**: switch saved Jellyfin accounts without signing out, with isolated library metadata, progress, annotations, study data, credentials and settings. Downloaded files use a shared per-device cache (`shared_downloads`) with per-profile references so the same book is never stored twice.
- Fuzzy search within the library.
- Book details page: cover, Markdown synopsis, tags, rating, credits, favorites, mark as read, and metadata editing.
- **Resumable download queue** with priority, concurrency limit, pause/resume/cancel from the download screen and **Downloads**, automatic retries with exponential backoff, `Range`/`If-Range` resume, integrity verification (size, archive signature, SHA-256), cleanup of temporary files, and persistence to resume after restarting the app.
- **Text-to-speech (TTS)** for EPUB and PDF: chapter/page selection, selected text, system voice/language, playback speed (0.5x–2.0x), play/pause/previous/next/stop controls and status in the UI. Audiobook mode reads sentence by sentence with timed pauses for commas, semicolons, sentence ends and paragraphs, strips punctuation/quotes/symbols that TTS engines may vocalize, expands abbreviations and normalizes numbers, URLs and e-mail addresses. While reading, the current sentence is highlighted in the text and the reader automatically turns pages as playback advances; platforms without an available TTS engine show a clear notice.
- **Dictionary, translation and Wikipedia** actions on selected text in EPUB and PDF, with source/target languages, optional result cache, clear offline messages, privacy notice, and a switch in Settings to disable external services entirely.
- **Page transitions** for CBZ/CBR, PDF and EPUB: **Disabled**, **Slide**, or **3D page curl** in **Settings → Appearance → Page transition**. Uses a single temporary snapshot, respects reduced-motion settings, saves progress only when the transition commits, skips animation while zooming/panning PDFs, uses a slide for double-page EPUB spreads and shorter durations for TTS-driven page changes.
- **Audiobook** player with playback speed, volume slider/mute, live progress percentage, resume, automatic repair of missing local paths for previously downloaded audiobooks, and a choice between offline download and Jellyfin streaming. Streaming uses a loopback Range-capable proxy backed by a persistent chunk cache (512 KiB parts, progressive fallback when the server ignores Range, 2 GiB cache cap with LRU pruning) and keeps the same listening progress and sync as downloaded playback.
- Optional background audio while reading a comic, PDF, or EPUB.
- Reading progress saved locally and synced with Jellyfin.
- **Cross-device sync with the Jellybris plugin**: annotations, 3-tier reading progress with `409` conflict resolution, batch updates of up to 100 books, client-owned JSON blobs, reading sessions with heartbeat and automatic inactivity closure, and reading statistics. Works offline-first with a local Isar queue and a degraded mode when the plugin is unavailable.
- **Achievements:** 87 cards across 9 categories, 5 rarity tiers with animated frames, multi-phase goals (audiobooks and comics at 1/5/10/50, notes, ratings, dictionary and Wikipedia), download/offline achievements (first download, portable library and offline reading sessions), showcase in Account settings, Reddit-style unlock popup, and per-profile sync via Client Data Blobs.
- **Active EPUB bookmarks:** create and remove bookmarks with the toolbar button, mobile bottom bar or `B` shortcut; bookmarks appear as amber ribbons in the page and integrate with the annotations panel, global search, editing, deletion and sync. The shared annotation editor now uses a wider dialog and a larger multiline note field.
- **Reading statistics** in **Settings → Reading progress and statistics**: total time, sessions, finished books, daily average, current and longest streak, breakdown of the last 30 days, and time per book.
- **Stage 7 — sync and annotations maturity:** conflict center with local/remote versions side by side (keep local, remote, both, or mark resolved); global offline search for notes/highlights/bookmarks with filters, sorting, pagination, and jump to book/page/CFI; JSON/Markdown/CSV export/import; local library backup/restore with SHA-256 and optional covers; sync diagnostics with per-book pending items, recent errors, and actions; reader settings (font, size, colors, view, direction, audio speed) synced via blobs; and the plugin administration panel in Jellyfin.
- Offline reader, themes (System, Light, Dark, AMOLED), language, and reading direction.
- Translations from the original app (including Spanish).

### Windows adaptation

- **Native desktop application** (Flutter + C++), not a web wrapper.
- **Navigation sidebar** with shortcuts to Library, Downloads, Continue reading, and Settings.
- **Keyboard shortcuts** throughout the app and in the readers.
- **Responsive grid** that adapts to the window size.
- **Mouse**: drag pages, scroll wheel, click on the sides to turn pages, zoom in comics.
- **Fullscreen (F11)**, minimum window size, and window centered on launch.
- **Windows paths**: database and logs in `%APPDATA%`, configurable downloads library (default `Documents\Jellybris`).
- **Installer and uninstaller**: per-user setup with `Uninstall-Jellybris.exe` and registration in **Settings → Apps → Installed apps** (Add/Remove Programs); optional local-data purge keeps downloaded books.
- **Streaming downloads** to disk (without loading the whole file into memory), with progress, cancellation, and retry.
- **Built-in CBR/RAR extraction**: 7-Zip (`7z.exe` + `7z.dll`) is bundled inside the app; no need to install WinRAR or 7-Zip.
- **Compatibility fixes**: Android/iOS calls guarded, zip-slip-safe extraction, valid Windows filenames (Unicode, reserved names, length), extension detection, complete removal of downloads, and several bugs from the original version.
- **System theme and language** respected by default.

---

## 📦 Installation

### Option A: standalone installer (recommended)

1. Download `Jellybris-Setup-Windows-x64.exe` from the [Releases](https://github.com/Amaru221/Jellybris/releases/latest) page.
2. Run it and click **Install**. It installs the app for your user in `%LOCALAPPDATA%\Programs\Jellybris`, creates shortcuts on the Desktop and in the Start menu, registers Jellybris in **Settings → Apps → Installed apps** (Add/Remove Programs) and includes `Uninstall-Jellybris.exe`. It optionally launches Jellybris when done and does not need administrator permissions or additional files.

### Option B: portable package (ZIP)

1. Download `Jellybris-Windows-x64.zip` from [Releases](https://github.com/Amaru221/Jellybris/releases/latest) (or use `dist/Jellybris-Windows-x64.zip` if you built it yourself) and extract it.
2. Run `Install-Jellybris.ps1` (right-click → *Run with PowerShell*) or run `jellybris.exe` directly from the extracted folder.
3. The `data` folder and the DLLs must remain next to the `.exe`.

If PowerShell blocks the script due to the execution policy:

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-Jellybris.ps1
```

> The build is not signed with a code certificate, so SmartScreen may show a warning the first time (*More info → Run anyway*).

### Verify the download (SHA-256)

Each Release publishes a `.sha256` alongside the installer and the ZIP. To check that the download is intact in PowerShell:

```powershell
Get-FileHash .\Jellybris-Setup-Windows-x64.exe -Algorithm SHA256
Get-Content .\Jellybris-Setup-Windows-x64.exe.sha256
Get-FileHash .\Jellybris-Windows-x64.zip -Algorithm SHA256
Get-Content .\Jellybris-Windows-x64.zip.sha256
```

The computed SHA-256 hash must match the one shown in the `.sha256` file and on the Release page.

> Note on hashes: Git commits and internal identifiers use **SHA-1** (it is Git's standard algorithm and the one GitHub supports for repositories). To verify downloads and publish Release checksums, **SHA-256** is used, never SHA-1.

### Uninstall

- **From Windows Settings:** open **Settings → Apps → Installed apps** (or **Control Panel → Programs and Features**), find **Jellybris** and choose **Uninstall**.
- **From the installation folder:** run `Uninstall-Jellybris.exe`.
- **Portable/ZIP fallback:** run `Uninstall-Jellybris.ps1`.

The uninstaller closes Jellybris, removes the app folder, shortcuts and the installed-apps registration. You can optionally delete local app data and the saved session; your downloaded books in `Documents\Jellybris` are not deleted.

### Android

1. Download `Jellybris-Android.apk` from [Releases](https://github.com/Amaru221/Jellybris/releases/latest).
2. Enable installation of apps from unknown sources for your file explorer/manager and open the APK.
3. The release build is signed; subsequent updates from within the app require the APK to use the same signing key.

### Linux (x64)

- **Portable package (`Jellybris-Linux-x64.tar.gz`)**: download it from [Releases](https://github.com/Amaru221/Jellybris/releases/latest), extract it, and run `./Jellybris-Linux-x64/jellybris` or `./install.sh` to install it for your user (`~/.local/opt/jellybris`, launcher, and shortcut). It includes `7zz` for CBR/RAR comics.
- **Debian/Ubuntu (`.deb`)**: `sudo apt install ./jellybris_2.14.0+24_amd64.deb` or `sudo dpkg -i jellybris_2.14.0+24_amd64.deb && sudo apt-get -f install`. It installs to `/opt/jellybris`, creates the `jellybris` command, desktop launcher, and icons.
- Each asset publishes its `.sha256` checksum; detailed instructions in [`docs/linux-packaging.md`](docs/linux-packaging.md).

### macOS (x64/Universal)

1. Download `Jellybris-macOS-x64.zip` from [Releases](https://github.com/Amaru221/Jellybris/releases/latest) and extract it.
2. Open `jellybris.app` (you can move it to **Applications** first).
3. The build is ad-hoc signed and not notarized. If Gatekeeper blocks the first launch, right-click the app → **Open** (or go to **System Settings → Privacy & Security → Open Anyway**). If you extracted it from a download, you can also run `xattr -dr com.apple.quarantine jellybris.app`.
4. The asset includes its `.sha256` checksum.

### iOS (unsigned)

- `Jellybris-iOS-unsigned.ipa` is the 2.14.0+24 release build for iOS 15.0 or later, **without code signing**. It cannot be installed as-is on a physical device: sign it with your own Apple Developer certificate and provisioning profile (Xcode, Apple Configurator, AltStore/Sideloadly, or your MDM) before installing. The asset includes its `.sha256` checksum.

> To sync annotations, progress, sessions, reader settings, and statistics across Windows, macOS, Linux, Android, and iOS, install the **Jellybris plugin 0.2.3.0** on your Jellyfin server (see the next section).

---

## 🚀 Getting started

1. **Connect**: enter your Jellyfin server URL, for example `http://192.168.1.20:8096` or `https://jellyfin.mydomain.com`. If you omit `http://`, the app adds it.
2. Your library must be of type **Books** in Jellyfin (the one created by the [Jellyfin Bookshelf](https://github.com/jellyfin/jellyfin-plugin-bookshelf) plugin with the *Books* collection type).
3. Tap a book to view its details page and choose **Download**. When it finishes, the button changes to **Read**/**Listen**.
4. Downloaded books appear in **Downloads** and **Continue reading**, and remain available offline.

### Formats

| Format | Reader | Notes |
| --- | --- | --- |
| `.pdf` | PDFium (`pdfrx`) | Zoom, search, selection, highlights, notes, bookmarks, and progress |
| `.epub` | Epub.js + WebView (classic EPUB on Linux) | Side table of contents, external links, annotations, and progress by CFI |
| `.cbz`, `.zip` | Image viewer | Safe Dart extraction, zoom, and optional audio |
| `.cbr`, `.rar` | Image viewer | Extraction with 7-Zip bundled in the app |
| `.mp3`, `.m4a`, `.m4b`, `.flac`, `.wav` | Audio player | Speed, ±30 s, resume |
| `.mobi`, `.azw3`, `.kpf`, `.cbt`, `.cb7` | — | Not supported (same as the original JellyBook) |

The actual availability of each audio format depends on your Jellyfin server and the Windows decoder.

---

## 🔄 Cross-device sync with the Jellybris plugin

Jellybris can sync your reading activity across multiple devices and your **Jellyfin** server via its own **Jellybris** plugin, a Jellyfin 12.x (.NET 10) plugin with per-user isolated SQLite storage.

- **Plugin repository:** https://github.com/Amaru221/Jellyfin.Plugin.Jellybris
- **Jellyfin repository manifest:** `https://raw.githubusercontent.com/Amaru221/Jellyfin.Plugin.Jellybris/main/manifest.json`
- **License:** MIT.

### What it syncs

| Data | Details |
| --- | --- |
| **Annotations** | Highlights, notes, and bookmarks per user and book (`/Jellybris/Annotations`), with soft deletion (tombstones) and incremental sync. |
| **Reading progress** | Three tiers: universal (`percentage`, `position`, `isFinished`), per page (`currentPage`/`totalPages`), and per chapter (`chapterIndex`, `chapterTitle`, `pageInChapter`, `totalPagesInChapter`), with `revision` and a `409` conflict if another device read later (`/Jellybris/Progress/{itemId}`), plus batch updates of up to 100 books (`/Jellybris/Progress/batch`). |
| **Client-owned data** | Opaque JSON blobs per user and book (`/Jellybris/Blobs`), for example reader settings, personal bookmarks, or quotes; limit of 64 KiB per blob. They must not contain passwords, tokens, or secrets. |
| **Reading sessions** | `start` / `heartbeat` / `end` cycle (`/Jellybris/Sessions`) with automatic closure of inactive sessions via a scheduled Jellyfin task. The timeout is configurable in the plugin (30 minutes by default). |
| **Statistics** | Read-only `/Jellybris/Statistics` endpoint with total reading time, number of sessions, finished books, daily average, current and longest streak, breakdown of the last 30 days, and time per book. |

### How sync works

- **Per-user isolation:** `userId` is always taken from the authenticated Jellyfin token (never from the request body) and each user's data is isolated in SQLite (`<Jellyfin DataPath>/Jellybris/annotations.db`).
- **Access control:** before reading or writing annotations, progress, blobs, or sessions, the plugin checks that the user has access to the `itemId` in the Jellyfin library.
- **Local-first / offline-first:** the app first saves to Isar (including the `ReadingProgressLocal` and `ClientDataBlobLocal` collections) and queues pending changes. On sign-in, when opening a book, when progress changes, or when connectivity is restored, pending changes are uploaded and server updates are downloaded.
- **Cross-device resume:** when opening a book, the app queries the plugin's remote progress and applies it to the local position (`progress`, `epubCfi`, `pageNum`) before loading the reader.
- **Conflict resolution:** if two devices modify the same book, the server rejects the stale change with `409 Conflict` and returns its current state. The app merges progress without losing the highest position or `isFinished`, merges JSON blobs keeping local keys, and retries the upload. In batches, conflicts are reported per item without discarding valid changes.
- **Reading sessions:** the EPUB, PDF, CBZ/CBR, and audiobook readers start the session when the book is opened, send a `heartbeat` every minute, and close it on exit; inactive sessions are closed automatically in Jellyfin (30 minutes by default, configurable in the plugin).
- **Degraded mode:** if the plugin is not installed or the server is unavailable, Jellybris lets you keep reading and saving progress and annotations locally, shows the degraded status in **Settings → Reading progress and statistics**, and retries sync later.
- **Security:** the Jellyfin session is managed with the device's secure store; client blobs must not be used to store secrets.

### Install the plugin in Jellyfin

1. In Jellyfin, open **Dashboard → Plugins → Repositories**.
2. Add a new repository named, for example, `Jellybris`, with this URL:

```text
https://raw.githubusercontent.com/Amaru221/Jellyfin.Plugin.Jellybris/main/manifest.json
```

3. Save, refresh the plugin catalog, and look for **Jellybris** version **`0.2.3.0`** (requires **Jellyfin 12.x**).
4. Install it and restart Jellyfin when prompted.

### Plugin administration panel

With the Jellyfin administrator role, open **Dashboard → Plugins → Jellybris** to view the status/version/ABI, enable or disable modules (annotations, progress, blobs, sessions, and statistics), adjust limits and the session timeout, inspect SQLite size/schema/integrity, and download or restore database backups with SHA-256 validation.

### Downloads and reading aids documentation

- [`docs/downloads.md`](docs/downloads.md): resumable downloads, queue, retries, and integrity checks.
- [`docs/reading-aids.md`](docs/reading-aids.md): TTS, dictionary, translation, Wikipedia, privacy, and offline behavior.
- [`docs/page-transitions.md`](docs/page-transitions.md): page transition modes, 3D curl implementation, caching, and reader integration.

### Stage 7 and sync documentation

- [`docs/annotation-conflicts.md`](docs/annotation-conflicts.md): annotation conflict center.
- [`docs/annotation-search.md`](docs/annotation-search.md): global offline search and jump to book/page/CFI.
- [`docs/annotation-transfer-backup.md`](docs/annotation-transfer-backup.md): export/import annotations and library backup/restore.
- [`docs/sync-diagnostics.md`](docs/sync-diagnostics.md): advanced sync diagnostics.
- [`docs/reader-settings-sync.md`](docs/reader-settings-sync.md): reader settings via Client Data Blobs.
- [`docs/plugin-reading-sync.md`](docs/plugin-reading-sync.md) and [`docs/plugin-sync-ui.md`](docs/plugin-sync-ui.md): offline-first integration and sync UI.

Detailed plugin documentation (API, storage, sessions, statistics, administration panel, and installation) is in [`Jellyfin.Plugin.Jellybris/docs`](https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/tree/main/docs), and the plugin release is at https://github.com/Amaru221/Jellyfin.Plugin.Jellybris/releases/tag/v0.2.3.0.

---

## ⌨️ Keyboard shortcuts

### Application

| Shortcut | Action |
| --- | --- |
| `Ctrl + K` | Open search |
| `Ctrl + 1` … `Ctrl + 4` | Library, Downloads, Continue reading, Settings |
| `F11` | Toggle fullscreen (also a button in the sidebar) |

### Comic reader (CBZ/CBR)

| Shortcut / mouse | Action |
| --- | --- |
| `←` / `→` (or `A`/`D` depending on direction) | Previous / next page |
| `↑` / `↓`, `PgUp` / `PgDn`, `Space` | Navigate |
| `Home` / `End` | First / last page |
| `+` / `-` / `0` | Zoom + / Zoom − / Fit |
| Clicking the sides, scroll wheel, or drag | Turn page |
| `F11` | Fullscreen |
| Music note button | Choose background audio |

### PDF reader

| Shortcut | Action |
| --- | --- |
| `←` / `→`, `PgUp` / `PgDn`, `Space` | Previous / next page |
| `Home` / `End` | First / last page |
| `F11` | Fullscreen |

### Audiobooks

| Shortcut | Action |
| --- | --- |
| `Space` | Play / pause |
| `←` / `→` | Rewind / forward 15 s |
| `F11` | Fullscreen |

---

## 🗂️ Where data is stored

| Data | Location |
| --- | --- |
| Database, logs, preferences | `%APPDATA%\user\Jellybris\` (Release build) |
| Downloaded library | `Documents\Jellybris\` by default; changeable in **Settings → Library → Change folder** |
| Credentials | Windows secure store (`flutter_secure_storage`) and local preferences for the session |

Changing the library folder does not move existing downloads; it only affects new ones.

---

## 🛠️ Building from source

Requirements:

- Windows 10/11 x64.
- [Flutter](https://docs.flutter.dev/get-started/install/windows) 3.50 or higher (Dart 3.14+).
- Visual Studio 2022/2026 with the **Desktop development with C++** workload.
- Symlink support for plugins (enable **Developer Mode** in Windows, or run the terminal as administrator).

```powershell
git clone --recurse-submodules <this-repository> Jellybris
cd Jellybris
flutter pub get
flutter test
flutter build windows --release
```

The executable ends up at `build\windows\x64\runner\Release\jellybris.exe`.

To generate the distributable package (folder + ZIP in `dist/`):

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\package_windows.ps1
```

### macOS and iOS

Requirements:

- macOS with Xcode (on Intel Macs, Xcode 16.4 is the latest supported version; Xcode 26 requires Apple Silicon) and CocoaPods.
- Flutter 3.50 or higher (Dart 3.14+).

```sh
git clone --recurse-submodules <this-repository> Jellybris
cd Jellybris
flutter pub get
flutter build macos --release
flutter build ios --release --no-codesign
```

- macOS app: `build/macos/Build/Products/Release/jellybris.app` (ad-hoc signed, universal x86_64/arm64). Generate the release ZIP with `ditto -c -k --keepParent --sequesterRsrc build/macos/Build/Products/Release/jellybris.app Jellybris-macOS-x64.zip`.
- iOS app: `build/ios/iphoneos/Runner.app`; package it as an unsigned IPA under `Payload/Runner.app` or build a signed IPA with your Apple Developer certificate/provisioning profile for device installation.

The macOS target includes the network client/server entitlements and App Transport Security exceptions needed for Jellyfin (including HTTP on the local network) and the loopback streaming proxy; iOS uses `just_audio`/AVPlayer and `UIBackgroundModes: audio`.

### Relevant structure

```
assets/images/
  logo_1024.png, logo_512.png, logo_192.png   Jellybris icons
  NoCoverArt.png, ProfilePicture.png          Generic placeholders
lib/
  main.dart                         Startup, window, providers, theme/language
  screens/homeScreen.dart           Desktop sidebar + mobile navigation
  screens/loginScreen.dart          Responsive login
  screens/MainScreens/              Library, Search, Downloads, Continue, Settings
  screens/infoScreen.dart           Book details and actions
  screens/downloaderScreen.dart     Download screen backed by the resumable queue
  services/download_manager.dart    Resumable download queue (pause/resume/cancel/retries)
  services/download_preparer.dart   Extraction, metadata parsing, integrity checks
  services/tts_service.dart         TTS controller and engine abstraction
  services/reading_lookup_service.dart  Dictionary, translation and Wikipedia with cache
  widgets/tts_panel.dart            TTS panel and compact playback bar
  widgets/lookup_dialog.dart        Dictionary/translation/Wikipedia dialog
  screens/readingScreens/           PDF, EPUB, CBZ/CBR, and audiobooks
  screens/reading_statistics_screen.dart  Reading statistics and sync status
  services/annotation_api.dart       REST annotations client for the plugin
  services/reading_sync_*.dart      Client, Isar repository, offline-first engine, and reading controller
  services/reading_session_tracker.dart  start/heartbeat/end sessions from the readers
  services/archive_extractor.dart   ZIP (Dart) and RAR (bundled 7-Zip / unrar on mobile)
  utils/app_paths.dart              Paths, safe names, URL, natural sort
  utils/background_service_compat.dart  Mobile-only plugin compatibility
  utils/scroll_behavior.dart        Mouse drag on desktop
windows/
  runner/                           C++ runner (icon, metadata, version)
  tools/                            7z.exe + 7z.dll + license (RAR extraction)
scripts/                            Packaging and installation
test/                               Unit and widget tests
LICENSE.md                          Jellybris MIT license + original JellyBook notice
THIRD_PARTY_NOTICES.md              Notices for JellyBook, submodules, 7-Zip, and dependencies
```

---

## 📄 License and credits

- **Jellybris:** Copyright (c) 2026 **Amaru221**. MIT License.
- **Based on JellyBook:** https://github.com/JellyBookOrg/JellyBook — Copyright (c) 2022 Kara. MIT License. The original copyright notice and the full MIT text are preserved in `LICENSE.md`; the `tentacle` submodule and the vendored copy of `jellybook_epub_view` have their own MIT notices in `THIRD_PARTY_NOTICES.md`.
- **7-Zip:** LGPL-2.1+ with the unRAR restriction; license included in `data\tools\7z-License.txt`.
- Flutter, Tentacle, `pdfrx`, `flutter_inappwebview`/Epub.js, `audioplayers`, `jellybook_epub_view`, Isar, and the rest of the dependencies retain their respective licenses (see `THIRD_PARTY_NOTICES.md` and the licenses page inside the app).
