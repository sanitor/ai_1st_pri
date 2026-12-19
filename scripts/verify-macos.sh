#!/bin/bash
# Verify a locally signed release before publishing it.
set -euo pipefail
tag=${1:?version tag required}
cert=${MACOS_SIGNING_CERT_SHA1:-}
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
if [[ ${2:-} != --ad-hoc ]]; then [[ "$cert" =~ ^[a-fA-F0-9]{40}$ ]]; fi
file="AI-1st-Pri-Legacy-$tag-macOS-universal.dmg"
expected="$(shasum -a 256 "$file")"
[[ "$expected" == "$(cat "$file.sha256")" ]]
hdiutil verify "$file"
tmp=$(mktemp -d)
cleanup() {
  if [[ -d "$tmp/mnt/AI 一小 Legacy.app" ]]; then hdiutil detach "$tmp/mnt" >/dev/null; fi
  rmdir "$tmp/mnt" "$tmp" 2>/dev/null || true
}
trap cleanup EXIT
mode=${2:-}
verify_signature() {
  if [[ "$mode" == --ad-hoc ]]; then
    codesign --verify --strict "$1"
    codesign -dv "$1" 2>&1 | grep '^Signature=adhoc$' >/dev/null
    return
  fi
  codesign --verify --strict --verbose=1 -R="certificate leaf = H\"$cert\"" "$1"
}
verify_signature "$file"
mkdir "$tmp/mnt"
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$tmp/mnt" "$file" >/dev/null
app="$tmp/mnt/AI 一小 Legacy.app"
verify_signature "$app"
codesign --verify --deep --strict "$app"
for framework in "$app/Contents/Frameworks/"*.framework; do verify_signature "$framework"; done
plist="$app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleShortVersionString raw "$plist")" == "${tag#v}" ]]
[[ "$(plutil -extract CFBundleIdentifier raw "$plist")" == io.github.sanitor.ai1stpri ]]
lipo "$app/Contents/MacOS/ai_1st_school_overlay" -verify_arch arm64 x86_64
echo "$expected"
