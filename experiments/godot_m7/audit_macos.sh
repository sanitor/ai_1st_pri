#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
engine=${GODOT:-godot}
work=$(mktemp -d)
cleanup() {
  if [[ -n "${pid:-}" ]]; then kill "$pid" 2>/dev/null || true; fi
  if [[ -f "$work/engine.log" ]]; then cat "$work/engine.log"; fi
  rm -rf "$work"
}
trap cleanup EXIT
swiftc "$here/window/audit.swift" -o "$work/check"
M7_AUDIT_DIR="$work" "$engine" --path "$here/window" --audio-driver Dummy --quit-after 1800 >"$work/engine.log" 2>&1 &
pid=$!
LC_ALL=C "$work/check" "$work" "$pid" "$@"
wait "$pid"
unset pid
