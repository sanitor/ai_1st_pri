#!/bin/bash
# Package the tested app, then verify the actual read-only disk image.
set -euo pipefail
cd "$(dirname "$0")/.."
tag=v$(tr -d '\r\n' < VERSION)
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ && "${1:-$tag}" == "$tag" ]]
[[ $(uname -m) == arm64 ]]
name="AI-First-Pri-$tag-macOS-arm64.dmg"
tmp=$(mktemp -d)
cleanup() {
  if [[ -d "$tmp/mount/AI First Pri.app" ]]; then
    hdiutil detach "$tmp/mount" || return 1
  fi
  rm -r "$tmp"
}
trap cleanup EXIT
mkdir "$tmp/source"
ditto "${DMG_SOURCE:-dist}/AI First Pri.app" "$tmp/source/AI First Pri.app"
ln -s /Applications "$tmp/source/Applications"
hdiutil create -volname "AI First Pri $tag" -srcfolder "$tmp/source" -format UDZO -fs HFS+ "$tmp/$name"
hdiutil verify "$tmp/$name"
hdiutil attach -readonly -nobrowse -mountpoint "$tmp/mount" "$tmp/$name"
app="$tmp/mount/AI First Pri.app"
codesign --verify --deep --strict "$app"
[[ "v$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" == "$tag" ]]
for binary in "$app/Contents/MacOS/"*; do
  [[ -L "$binary" ]] && continue
  lipo "$binary" -verify_arch arm64
done
# Exercise the installation path and keep crash diagnostics in the CI log.
ditto "$app" "$tmp/AI First Pri.app"
hdiutil detach "$tmp/mount"
codesign --verify --deep --strict "$tmp/AI First Pri.app"
"$tmp/AI First Pri.app/Contents/MacOS/AI First Pri" --check 2>&1 | tee "$tmp/check.log"
grep -F 'PASS 144 poses' "$tmp/check.log"
grep -F 'PASS LOD:' "$tmp/check.log"
if grep -F 'ERROR:' "$tmp/check.log"; then exit 1; fi
mv "$tmp/$name" dist/
cd dist
shasum -a 256 "$name" > "$name.sha256"
shasum -a 256 -c "$name.sha256"
