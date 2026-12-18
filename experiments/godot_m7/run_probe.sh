#!/usr/bin/env bash
# Run in a disposable project. Never write generated scenes into the source tree.
set -euo pipefail
mode=${1:-probe}
case "$mode" in
  probe|duo|demo|inspect|bench) ;;
  *) echo "usage: $0 [probe|duo|demo|inspect|bench]" >&2; exit 2 ;;
esac
here=$(cd "$(dirname "$0")" && pwd)
engine=${GODOT:-godot}
pin=0a7b08b74a5a7e684d3242cf3f1140cffed023cb
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
project="$work/probe"
mkdir -p "$project"
"$engine" --version
git init -q "$work/upstream"
git -C "$work/upstream" remote add origin https://github.com/Team-Figoose/Configura.git
git -C "$work/upstream" fetch -q --depth=1 --filter=blob:none origin "$pin"
git -C "$work/upstream" restore --source="$pin" --worktree -- \
  ':(glob)addons/Configura/**/*.gd' 'addons/Configura/icons' 'addons/Configura/LICENSE.txt' \
  ':(exclude)addons/Configura/!example'
cp -R "$work/upstream/addons" "$project/"
cp "$here/probe.gd" "$here"/duo/*.gd "$project/"
cat > "$project/project.godot" <<'PROJECT'
config_version=5
[application]
config/name="M7 compatibility probe"
[rendering]
renderer/rendering_method="gl_compatibility"
PROJECT
if [[ "$mode" == bench ]]; then
  cp "$here/bench/bench.gd" "$project/"
  cat >> "$project/project.godot" <<'DISPLAY'
[display]
window/size/transparent=true
window/size/borderless=true
window/size/always_on_top=true
window/per_pixel_transparency/allowed=true
window/dpi/allow_hidpi=true
DISPLAY
fi
"$engine" --headless --path "$project" --import >"$work/import.log" 2>&1 || { cat "$work/import.log"; exit 1; }
case "$mode" in
  bench)
    if [[ "${M7_METAL:-0}" != 1 ]]; then bash "$here/bench/build.sh" "$work"; fi
    cc -Wall "$here/bench/sample.c" -o "$work/sample"
    "$work/sample" $$ >/dev/null
    python3 "$here/bench/run.py" "$work" "$engine"
    exit 0 ;;
  probe) args=(--headless --quit-after 30 -s probe.gd); marker='PASS 10 controlled rebuilds' ;;
  duo) args=(--headless --fixed-fps 60 --quit-after 360 -s duo.gd); marker='PASS 5 shared clips' ;;
  demo) args=(--resolution 900x360 -s duo.gd -- --demo); marker='PASS GLB roundtrip' ;;
  inspect) args=(--resolution 450x180 --quit-after 90 -s duo.gd -- --inspect); marker='PASS rendered uniform change at 180' ;;
esac
"$engine" --path "$project" --audio-driver Dummy "${args[@]}" 2>&1 | tee "$work/result.log"
# GDScript assertion failures can still leave a zero process exit status.
grep -q "^$marker" "$work/result.log"
if grep -E 'ERROR:|SCRIPT ERROR:' "$work/result.log" "$work/import.log"; then exit 1; fi
