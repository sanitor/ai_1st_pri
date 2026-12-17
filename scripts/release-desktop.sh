#!/bin/bash
# Called only on a version tag after both CI jobs have succeeded.
set -euo pipefail
cd "$(dirname "$0")/.."
tag=${1:?version tag required}
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
sha=$(git rev-parse HEAD)
[[ "$(git rev-parse "refs/tags/$tag^{commit}")" == "$sha" ]]
notes="docs/releases/$tag.md"
test -s "$notes"
api="repos/$GITHUB_REPOSITORY/releases"
draft=$(gh api "$api" --paginate --jq ".[] | select(.tag_name == \"$tag\")")
zip="AI-1st-Pri-$tag-Windows-x64.zip"
dmg="AI-1st-Pri-$tag-macOS-universal.dmg"
cd dist
# PowerShell writes CRLF. Compare the full checksum line including its filename.
[[ "$(shasum -a 256 "$zip")" == "$(tr -d '\r' < "$zip.sha256")" ]]
unzip -tq "$zip"

if [[ -n "$draft" ]]; then
  jq -e --arg sha "$sha" '.draft and .prerelease and .target_commitish == $sha' <<< "$draft" >/dev/null
fi

# A developer-signed draft must be pinned to this exact commit.
if [[ -z "$draft" ]]; then
  echo "A developer-signed draft is required for $tag" >&2
  exit 1
fi
for asset in "$dmg" "$dmg.sha256"; do
  id=$(jq -er --arg name "$asset" '.assets[] | select(.name==$name) | .id' <<< "$draft")
  gh api -H 'Accept: application/octet-stream' "$api/assets/$id" > "$asset"
done
../scripts/verify-macos.sh "$tag"

release="$api/$(jq -er .id <<< "$draft")"
gh release upload "$tag" "$zip" "$zip.sha256" --clobber
snapshot=$(gh api "$release")
jq -e --arg sha "$sha" '.draft and .prerelease and .target_commitish == $sha and (.assets|length)==4' <<< "$snapshot" >/dev/null
for asset in "$zip" "$zip.sha256" "$dmg" "$dmg.sha256"; do
  digest=$(shasum -a 256 "$asset" | cut -d' ' -f1)
  jq -e --arg name "$asset" --arg hash "sha256:$digest" \
    '.assets[] | select(.name==$name and .digest==$hash and .state=="uploaded")' <<< "$snapshot" >/dev/null
done
gh api --method PATCH "$release" -F draft=false -F prerelease=true --jq .html_url
