#!/bin/bash
# Run on the developer Mac after pushing main. Secrets never leave the Keychain.
set -euo pipefail
cd "$(dirname "$0")/.."
tag=${1:?version tag required}
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ -z "$(git status --porcelain)" ]] || { echo 'Commit or stash changes first.' >&2; exit 1; }
sha=$(git rev-parse HEAD)
[[ "$(git ls-remote origin refs/heads/main | cut -f1)" == "$sha" ]]
[[ -z "$(git ls-remote origin "refs/tags/$tag")" ]]
export MACOS_SIGNING_CERT_SHA1=$(gh variable get MACOS_SIGNING_CERT_SHA1)
[[ "$MACOS_SIGNING_CERT_SHA1" =~ ^[a-fA-F0-9]{40}$ ]]
export SIGN_IDENTITY="$MACOS_SIGNING_CERT_SHA1"
notes="docs/releases/$tag.md"
test -s "$notes"
(cd apps/legacy && flutter pub get --enforce-lockfile)
scripts/package-macos.sh "$tag"
(cd dist && ../scripts/verify-macos.sh "$tag")
git diff --exit-code
file="dist/AI-1st-Pri-Legacy-$tag-macOS-universal.dmg"
gh release create "$tag" --draft --prerelease --target "$sha" \
  --title "AI 一小 $tag · 3D Windows + Legacy Windows/macOS Alpha" --notes-file "$notes" "$file" "$file.sha256"
echo "Draft uploaded. Push tag $tag at $sha to trigger the release checks."
