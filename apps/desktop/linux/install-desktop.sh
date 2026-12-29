#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
LAUNCHER="$APP_DIR/AI First Pri"
ICON="$APP_DIR/runtime/classroom.svg"
APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
DESKTOP_FILE="$APPS_DIR/ai-first-pri.desktop"

if [[ "${1:-}" == "--uninstall" ]]; then
  rm -f "$DESKTOP_FILE"
  echo "Removed $DESKTOP_FILE"
  exit 0
fi

if [[ ! -x "$LAUNCHER" ]]; then
  echo "Launcher not found: $LAUNCHER" >&2
  exit 1
fi

mkdir -p "$APPS_DIR"
cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=AI First Pri
GenericName=AI Agent Classroom
Comment=Tiny 3D classroom overlay for coding agents
Exec="$LAUNCHER"
Icon=$ICON
Terminal=false
Categories=Development;Utility;
StartupWMClass=AI 1st Pri Clay Study
EOF

chmod 644 "$DESKTOP_FILE"
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
fi
echo "Installed desktop entry: $DESKTOP_FILE"
