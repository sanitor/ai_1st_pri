#!/usr/bin/env bash
# Run from the repository or this folder. Encode only frames produced by Godot.
set -euo pipefail
here=$(cd "$(dirname "$0")/../.." && pwd)
engine=${GODOT:-godot}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
render_figure() {
  local size=$1
  shift
  "$engine" --path "$here" --rendering-method mobile --rendering-driver metal \
    --resolution "$size" --audio-driver Dummy --quit-after 240 -s study.gd -- "$@"
}
if [[ ${1:-} == --realtime ]]; then
  render_figure 668x888 --perspective --ssao --silhouette --sheet "$work/perspective-mask.png"
  render_figure 668x888 --perspective --ssao --sheet "$work/perspective.png"
  render_figure 408x540 --perspective --no-ao --save "$work/off.png"
  render_figure 408x540 --perspective --save "$work/baked.png"
  render_figure 408x540 --perspective --ssao --save "$work/realtime.png"
  render_figure 136x180 --perspective --ssao --desktop --clear --save "$work/desktop.png"
  animation=realtime.webp
  outputs=(perspective-mask.png perspective.png off.png baked.png realtime.png desktop.png)
  options=(--perspective --ssao)
else
  animation=write.webp
  outputs=(silhouette.png views.png front.png angle.png small.png tiny.png)
  options=()
  render_figure 136x180 --check | grep 'PASS 144 poses'
  render_figure 668x888 --silhouette --sheet "$work/silhouette.png"
  render_figure 668x888 --sheet "$work/views.png"
  render_figure 680x900 --save "$work/front.png"
  render_figure 680x900 --save "$work/angle.png" --angle -35
  render_figure 136x180 --save "$work/small.png" --clear
  render_figure 91x120 --save "$work/tiny.png" --clear
fi
mkdir "$work/frames"
render_figure 408x540 --frames "$work/frames" ${options[@]+"${options[@]}"}
frames=()
for i in {0..143}; do
  printf -v frame "%03d.png" "$i"
  frames+=(-d "$((33 + (i%3 == 2)))" "$work/frames/$frame")
done
img2webp -loop 0 -lossy -q 91 "${frames[@]}" -o "$work/$animation"
if [[ $animation == realtime.webp ]]; then
  mkdir "$work/small"
  render_figure 136x180 --perspective --ssao --desktop --clear --frames "$work/small"
  img2webp -loop 0 -lossy -q 91 "${frames[@]/\/frames\//\/small\/}" -o "$work/desktop.webp"
  outputs+=(desktop.webp)
fi
mkdir -p "$here/generated/previews"
for output in "${outputs[@]}" "$animation"; do
  cp "$work/$output" "$here/generated/previews/$output"
done
