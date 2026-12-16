#!/usr/bin/env bash
# Installs Jellybris for the current user from the extracted portable bundle.
# Usage: ./install.sh
# Optional overrides: JELLYBRIS_PREFIX, JELLYBRIS_BIN_DIR
set -euo pipefail

SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="${JELLYBRIS_PREFIX:-$HOME/.local/opt/jellybris}"
BIN_DIR="${JELLYBRIS_BIN_DIR:-$HOME/.local/bin}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
APPS_DIR="$DATA_HOME/applications"
ICON_BASE="$DATA_HOME/icons/hicolor"

if [[ ! -x "$SOURCE/jellybris" ]]; then
  echo "jellybris executable not found next to this script. Extract the full tar.gz first." >&2
  exit 1
fi

mkdir -p "$PREFIX" "$BIN_DIR" "$APPS_DIR" "$ICON_BASE/512x512/apps" "$ICON_BASE/192x192/apps"

if [[ "$SOURCE" != "$PREFIX" ]]; then
  # Copy the bundle contents (binary, lib/, data/ including 7zz, docs).
  cp -a "$SOURCE/." "$PREFIX/"
fi
chmod 0755 "$PREFIX/jellybris" "$PREFIX/data/tools/7zz" 2>/dev/null || true

# Icons bundled in the Flutter assets.
if [[ -f "$PREFIX/data/flutter_assets/assets/images/logo_512.png" ]]; then
  cp "$PREFIX/data/flutter_assets/assets/images/logo_512.png" "$ICON_BASE/512x512/apps/jellybris.png"
fi
if [[ -f "$PREFIX/data/flutter_assets/assets/images/logo_192.png" ]]; then
  cp "$PREFIX/data/flutter_assets/assets/images/logo_192.png" "$ICON_BASE/192x192/apps/jellybris.png"
fi

ln -sf "$PREFIX/jellybris" "$BIN_DIR/jellybris"

DESKTOP="$APPS_DIR/com.amaru221.jellybris.desktop"
if [[ -f "$PREFIX/jellybris.desktop" ]]; then
  sed "s|^Exec=jellybris %U$|Exec=$PREFIX/jellybris %U|" \
    "$PREFIX/jellybris.desktop" > "$DESKTOP"
else
  cat > "$DESKTOP" <<EOF
[Desktop Entry]
Name=Jellybris
GenericName=Jellyfin Book Reader
Comment=Read ebooks, comics, PDFs and listen to audiobooks from Jellyfin
Exec=$PREFIX/jellybris %U
Icon=jellybris
Terminal=false
Type=Application
Categories=Office;Viewer;Education;
Keywords=jellyfin;ebook;epub;comic;cbz;cbr;pdf;audiobook;
StartupNotify=true
StartupWMClass=com.amaru221.jellybris
EOF
fi

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f "$ICON_BASE" >/dev/null 2>&1 || true
fi

echo "Jellybris installed in $PREFIX"
echo "Launcher created at $BIN_DIR/jellybris"
if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
  echo "Note: $BIN_DIR is not in PATH; add it or run $PREFIX/jellybris directly."
fi
