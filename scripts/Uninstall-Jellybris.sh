#!/usr/bin/env bash
# Uninstalls the per-user Jellybris installation created by install.sh.
# Usage: ./uninstall.sh [--purge]
# --purge also removes the local database, preferences and cache.
set -euo pipefail

PREFIX="${JELLYBRIS_PREFIX:-$HOME/.local/opt/jellybris}"
BIN_DIR="${JELLYBRIS_BIN_DIR:-$HOME/.local/bin}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
APPS_DIR="$DATA_HOME/applications"
ICON_BASE="$DATA_HOME/icons/hicolor"

rm -f "$APPS_DIR/com.amaru221.jellybris.desktop"
rm -f "$ICON_BASE/512x512/apps/jellybris.png"
rm -f "$ICON_BASE/192x192/apps/jellybris.png"
if [[ -L "$BIN_DIR/jellybris" ]]; then
  rm -f "$BIN_DIR/jellybris"
fi

if [[ "${1:-}" == "--purge" ]]; then
  rm -rf "$PREFIX" "$DATA_HOME/com.amaru221.jellybris" "$DATA_HOME/jellybris" "$CACHE_HOME/com.amaru221.jellybris"
  echo "Jellybris uninstalled and local user data removed."
else
  rm -rf "$PREFIX"
  echo "Jellybris uninstalled. Your downloaded library and annotations were kept."
  echo "Run with --purge to remove local app data as well."
fi

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f "$ICON_BASE" >/dev/null 2>&1 || true
fi
