#!/bin/bash
# From the root of the repository, after rendering the 16:9 film.
set -eu
frames=$(mktemp -d)
trap 'rm -rf "$frames"' EXIT
ffmpeg -v error -i dist/film-v3/export/AI-First-Pri-16x9.mp4 \
  -vf "select='between(t,20,24.96)+between(t,31.72,33.21)+between(t,41.84,52.78)+between(t,55.5,57.36)',setpts=N/24/TB,fps=12,scale=960:540:flags=lanczos" "$frames/%04d.png"
img2webp -lossy -q 83 -m 3 -d 83 "$frames"/*.png -o docs/screenshots/slow.webp
