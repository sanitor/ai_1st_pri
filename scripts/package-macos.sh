#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
cd apps/legacy
version=$(awk '/^version: / {split($2,a,"+");print a[1]}' pubspec.yaml)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
if [[ -n ${1:-} && "$1" != "v$version" ]]; then
  echo "Tag $1 does not match pubspec version v$version" >&2
  exit 1
fi
flutter --no-version-check build macos --release --no-pub
app="build/macos/Build/Products/Release/ai_1st_school_overlay.app"
plist="$app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleShortVersionString raw "$plist")" == "$version" ]]
[[ "$(plutil -extract CFBundleIdentifier raw "$plist")" == io.github.sanitor.ai1stpri ]]
lipo "$app/Contents/MacOS/ai_1st_school_overlay" -verify_arch arm64 x86_64

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/AI 一小 Legacy.app"
ln -s /Applications "$stage/Applications"
cp "$root/LICENSE" "$stage/LICENSE.txt"
identity=${SIGN_IDENTITY:--}
# Sign from the inside out. Do not inherit Debug or get-task-allow entitlements.
for framework in "$stage/AI 一小 Legacy.app/Contents/Frameworks/"*.framework; do
  codesign --force --options runtime --timestamp=none --sign "$identity" "$framework"
done
codesign --force --options runtime --timestamp=none --sign "$identity" "$stage/AI 一小 Legacy.app"
codesign --verify --deep --strict "$stage/AI 一小 Legacy.app"
cd "$root"
mkdir -p dist
cd dist
file="AI-1st-Pri-Legacy-v$version-macOS-universal.dmg"
# A transient disk arbitration failure can occur on busy macOS runners.
for attempt in 1 2 3; do
  if hdiutil create -ov -volname "AI 一小 Legacy $version" -srcfolder "$stage" -format UDZO -fs HFS+ "$file"; then
    break
  fi
  if [[ $attempt == 3 ]]; then exit 1; fi
  sleep 4
done
if [[ -n ${SIGN_IDENTITY:-} ]]; then
  codesign --force --timestamp=none --sign "$identity" "$file"
  codesign --verify --strict "$file"
fi
hdiutil verify "$file"
shasum -a 256 "$file" > "$file.sha256"
shasum -a 256 -c "$file.sha256"
