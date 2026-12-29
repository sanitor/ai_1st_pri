#!/usr/bin/env bash
set -euo pipefail

UUID="ai-first-pri@sanitor.github.io"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SRC="$SCRIPT_DIR/gnome-extension"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions/$UUID"

if [[ "${1:-}" == "--uninstall" ]]; then
  if command -v gnome-extensions >/dev/null 2>&1; then
    gnome-extensions disable "$UUID" >/dev/null 2>&1 || true
  fi
  rm -rf "$DEST"
  echo "Removed GNOME Shell extension: $UUID"
  exit 0
fi

if [[ ! -f "$SRC/metadata.json" || ! -f "$SRC/extension.js" ]]; then
  echo "Missing GNOME extension source in $SRC" >&2
  exit 1
fi

mkdir -p "$DEST"
cp -f "$SRC/metadata.json" "$SRC/extension.js" "$DEST/"
echo "Installed GNOME Shell extension to $DEST"

if command -v gnome-extensions >/dev/null 2>&1; then
  if gnome-extensions enable "$UUID" >/dev/null 2>&1; then
    echo "Enabled GNOME Shell extension: $UUID"
  else
    echo "Extension files copied. On GNOME Wayland, log out and log back in once, then run:"
    echo "  gnome-extensions enable $UUID"
  fi
else
  echo "gnome-extensions CLI not found; enable $UUID in GNOME Extensions after logging back in."
fi
