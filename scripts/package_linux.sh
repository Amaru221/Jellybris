#!/usr/bin/env bash
# Builds the Linux release bundle and packages it as:
#   dist/Jellybris-Linux-x64.tar.gz        portable bundle + install/uninstall scripts
#   dist/jellybris_<version>_amd64.deb     Debian package (D-09)
#   dist/<asset>.sha256                    SHA-256 checksums
# Usage: bash scripts/package_linux.sh [--skip-build]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

SKIP_BUILD=0
if [[ "${1:-}" == "--skip-build" ]]; then
  SKIP_BUILD=1
fi

VERSION="$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml | head -n 1 | tr -d '[:space:]')"
if [[ -z "$VERSION" ]]; then
  echo "Could not read version from pubspec.yaml" >&2
  exit 1
fi

BUNDLE="$ROOT/build/linux/x64/release/bundle"
if [[ "$SKIP_BUILD" -eq 0 ]]; then
  command -v flutter >/dev/null 2>&1 || { echo "flutter was not found in PATH." >&2; exit 1; }
  echo "==> flutter pub get"
  flutter pub get
  echo "==> flutter build linux --release"
  flutter build linux --release
fi

if [[ ! -x "$BUNDLE/jellybris" ]]; then
  echo "Linux release build not found at $BUNDLE. Build it first." >&2
  exit 1
fi
if [[ ! -x "$BUNDLE/data/tools/7zz" ]]; then
  echo "Bundled 7-Zip extractor (data/tools/7zz) is missing from the build." >&2
  exit 1
fi

DIST="$ROOT/dist"
NAME="Jellybris-Linux-x64"
PORTABLE_DIR="$DIST/$NAME"
TARBALL="$DIST/$NAME.tar.gz"
DEB_FILE="$DIST/jellybris_${VERSION}_amd64.deb"
DEB_ROOT="$DIST/.deb-root"

rm -rf "$PORTABLE_DIR" "$DEB_ROOT"
rm -f "$TARBALL" "$TARBALL.sha256" "$DEB_FILE" "$DEB_FILE.sha256"
mkdir -p "$DIST"

echo "==> Creating portable bundle"
mkdir -p "$PORTABLE_DIR"
cp -a "$BUNDLE/." "$PORTABLE_DIR/"
chmod 0755 "$PORTABLE_DIR/jellybris" "$PORTABLE_DIR/data/tools/7zz"

for f in README.md LICENSE LICENSE.md THIRD_PARTY_NOTICES.md; do
  if [[ -f "$ROOT/$f" ]]; then
    cp "$ROOT/$f" "$PORTABLE_DIR/$f"
  fi
done
cp "$ROOT/docs/linux-platform.md" "$PORTABLE_DIR/linux-platform.md"
if [[ -f "$ROOT/docs/linux-packaging.md" ]]; then
  cp "$ROOT/docs/linux-packaging.md" "$PORTABLE_DIR/linux-packaging.md"
fi
cp "$ROOT/linux/packaging/com.amaru221.jellybris.desktop" "$PORTABLE_DIR/jellybris.desktop"
cp "$ROOT/linux/packaging/jellybris.png" "$PORTABLE_DIR/jellybris.png"
cp "$ROOT/scripts/Install-Jellybris.sh" "$PORTABLE_DIR/install.sh"
cp "$ROOT/scripts/Uninstall-Jellybris.sh" "$PORTABLE_DIR/uninstall.sh"
chmod 0755 "$PORTABLE_DIR/install.sh" "$PORTABLE_DIR/uninstall.sh"
chmod 0644 "$PORTABLE_DIR"/*.md "$PORTABLE_DIR/LICENSE" "$PORTABLE_DIR/jellybris.desktop" "$PORTABLE_DIR/jellybris.png" 2>/dev/null || true

# Document that the portable bundle already contains its launcher metadata.
printf '%s\n' "$VERSION" > "$PORTABLE_DIR/VERSION"
chmod 0644 "$PORTABLE_DIR/VERSION"

echo "==> Creating tar.gz"
tar -C "$DIST" -czf "$TARBALL" "$NAME"

echo "==> Creating .deb"
mkdir -p \
  "$DEB_ROOT/DEBIAN" \
  "$DEB_ROOT/opt/jellybris" \
  "$DEB_ROOT/usr/bin" \
  "$DEB_ROOT/usr/share/applications" \
  "$DEB_ROOT/usr/share/icons/hicolor/512x512/apps" \
  "$DEB_ROOT/usr/share/icons/hicolor/192x192/apps" \
  "$DEB_ROOT/usr/share/doc/jellybris"

cp -a "$BUNDLE/." "$DEB_ROOT/opt/jellybris/"
chmod 0755 "$DEB_ROOT/opt/jellybris/jellybris" "$DEB_ROOT/opt/jellybris/data/tools/7zz"
ln -s /opt/jellybris/jellybris "$DEB_ROOT/usr/bin/jellybris"
cp "$ROOT/linux/packaging/com.amaru221.jellybris.desktop" \
  "$DEB_ROOT/usr/share/applications/com.amaru221.jellybris.desktop"
cp "$ROOT/assets/images/logo_512.png" \
  "$DEB_ROOT/usr/share/icons/hicolor/512x512/apps/jellybris.png"
cp "$ROOT/assets/images/logo_192.png" \
  "$DEB_ROOT/usr/share/icons/hicolor/192x192/apps/jellybris.png"

for f in README.md LICENSE LICENSE.md THIRD_PARTY_NOTICES.md; do
  if [[ -f "$ROOT/$f" ]]; then
    cp "$ROOT/$f" "$DEB_ROOT/usr/share/doc/jellybris/$f"
  fi
done
cp "$ROOT/docs/linux-platform.md" "$DEB_ROOT/usr/share/doc/jellybris/linux-platform.md"
if [[ -f "$ROOT/docs/linux-packaging.md" ]]; then
  cp "$ROOT/docs/linux-packaging.md" "$DEB_ROOT/usr/share/doc/jellybris/linux-packaging.md"
fi
printf '%s\n' "$VERSION" > "$DEB_ROOT/usr/share/doc/jellybris/VERSION"
chmod 0644 "$DEB_ROOT/usr/share/applications/com.amaru221.jellybris.desktop" \
  "$DEB_ROOT/usr/share/icons/hicolor/512x512/apps/jellybris.png" \
  "$DEB_ROOT/usr/share/icons/hicolor/192x192/apps/jellybris.png" \
  "$DEB_ROOT/usr/share/doc/jellybris"/* 2>/dev/null || true

INSTALLED_SIZE="$(du -sk "$DEB_ROOT/opt/jellybris" "$DEB_ROOT/usr/share" | awk '{sum += $1} END {print sum}')"
cat > "$DEB_ROOT/DEBIAN/control" <<EOF
Package: jellybris
Version: $VERSION
Section: graphics
Priority: optional
Architecture: amd64
Maintainer: Amaru221 <https://github.com/Amaru221>
Installed-Size: $INSTALLED_SIZE
Depends: libc6, libgcc-s1, libstdc++6, libgtk-3-0 | libgtk-3-0t64, libsecret-1-0, liblzma5, libjsoncpp25 | libjsoncpp24, libcurl4t64 | libcurl4
Recommends: libgstreamer1.0-0, gstreamer1.0-plugins-base, gstreamer1.0-plugins-good, libasound2t64 | libasound2
Homepage: https://github.com/Amaru221/Jellybris
Description: Jellyfin ebook, comic, PDF and audiobook reader
 Jellybris is a native desktop reader for Jellyfin libraries adapted from
 JellyBook. It supports EPUB, PDF, CBZ/CBR comics and audiobooks, with
 offline-first highlights, notes and bookmarks.
EOF

cat > "$DEB_ROOT/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
chmod 0755 /opt/jellybris/jellybris /opt/jellybris/data/tools/7zz 2>/dev/null || true
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
fi
exit 0
EOF

cat > "$DEB_ROOT/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
fi
exit 0
EOF
chmod 0755 "$DEB_ROOT/DEBIAN/postinst" "$DEB_ROOT/DEBIAN/postrm"

if ! command -v dpkg-deb >/dev/null 2>&1; then
  echo "dpkg-deb was not found; install dpkg (or dpkg-dev) to build the .deb package." >&2
  exit 1
fi
dpkg-deb --build --root-owner-group "$DEB_ROOT" "$DEB_FILE" >/dev/null
rm -rf "$DEB_ROOT"

echo "==> Generating SHA-256 checksums"
(
  cd "$DIST"
  sha256sum "$NAME.tar.gz" > "$NAME.tar.gz.sha256"
  sha256sum "jellybris_${VERSION}_amd64.deb" > "jellybris_${VERSION}_amd64.deb.sha256"
)

echo ""
echo "Linux packages ready:"
ls -lh "$TARBALL" "$DEB_FILE" "$TARBALL.sha256" "$DEB_FILE.sha256"
echo ""
echo "Portable folder: $PORTABLE_DIR"
