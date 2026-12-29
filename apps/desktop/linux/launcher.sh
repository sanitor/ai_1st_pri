#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
RUNTIME="$APP_DIR/runtime"
ENGINE="$RUNTIME/godot"
NODE_BIN="$RUNTIME/node"

if [[ ! -x "$ENGINE" || ! -x "$NODE_BIN" ]]; then
  echo "Extract the entire archive before starting AI First Pri." >&2
  exit 1
fi

# Ensure common user/system CLI locations are visible when started from a desktop icon.
EXTRA_PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"
export PATH="${PATH:+$PATH:}$EXTRA_PATH"

check=false
demo=false
audit=false
display_driver=""
hit_mode=""
extra_args=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check)
      check=true
      shift
      ;;
    --demo)
      demo=true
      shift
      ;;
    --orca-check)
      audit=true
      shift
      ;;
    --display-driver)
      display_driver="${2:-}"
      shift 2
      ;;
    --polygon|--async-hit|--point-hit)
      hit_mode="$1"
      shift
      ;;
    *)
      extra_args+=("$1")
      shift
      ;;
  esac
done

if [[ "$check" == true ]]; then
  exec "$ENGINE" --path "$RUNTIME" --headless --quit-after 240 \
    -s study.gd -- --perspective --lod auto --blue --check
fi

if [[ -z "$display_driver" ]]; then
  if [[ -n "${DISPLAY:-}" ]]; then
    display_driver="x11"
  elif [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
    display_driver="wayland"
  else
    display_driver="x11"
  fi
fi

is_wayland=false
if [[ "$display_driver" == "wayland" || "${XDG_SESSION_TYPE:-}" == "wayland" || -n "${WAYLAND_DISPLAY:-}" ]]; then
  is_wayland=true
fi

if [[ -z "$hit_mode" ]]; then
  if [[ "$is_wayland" == true ]]; then
    hit_mode="--polygon"
  else
    hit_mode="--async-hit"
  fi
fi

cmd=(
  "$ENGINE"
  --path "$RUNTIME"
  --display-driver "$display_driver"
  --rendering-method mobile
  --rendering-driver vulkan
  --audio-driver Dummy
  --resolution 136x180
  -s study.gd
  --
  --perspective
  --lod auto
  --blue
  --ssao
  --overlay
  "$hit_mode"
  --projects
)

if [[ "$demo" == true ]]; then
  cmd+=(--classroom-demo)
else
  cmd+=(--orca-node "$NODE_BIN")
  if [[ "$audit" == true ]]; then
    cmd+=(--orca-check)
  fi
fi

if [[ ${#extra_args[@]} -gt 0 ]]; then
  cmd+=("${extra_args[@]}")
fi

exec "${cmd[@]}"
