#!/bin/bash
# Called only on a version tag after all desktop packages pass their checks.
set -euo pipefail
cd "$(dirname "$0")/.."
tag=${1:?version tag required}
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
sha=$(git rev-parse HEAD)
[[ "$(git rev-parse "refs/tags/$tag^{commit}")" == "$sha" ]]
notes="$PWD/docs/releases/$tag.md"
test -s "$notes"
api="repos/$GITHUB_REPOSITORY/releases"
draft=$(gh api "$api" --paginate --jq ".[] | select(.tag_name == \"$tag\")")
[[ "$tag" == "v$(tr -d '\r\n' < VERSION)" ]]
desktop="AI-First-Pri-$tag-Windows-x64.zip"
cd dist
[[ "$(sha256sum "$desktop")" == "$(tr -d '\r' < "$desktop.sha256")" ]]
unzip -tq "$desktop"
unzip -Z1 "$desktop" | grep -Fx 'AI First Pri.exe' >/dev/null
[[ "v$(unzip -p "$desktop" VERSION | tr -d '\r\n')" == "$tag" ]]
mac="AI-First-Pri-$tag-macOS-arm64.dmg"
[[ "$(sha256sum "$mac")" == "$(tr -d '\r' < "$mac.sha256")" ]]
linux="AI-First-Pri-$tag-Linux-x64.tar.gz"
[[ "$(sha256sum "$linux")" == "$(tr -d '\r' < "$linux.sha256")" ]]
tar -tzf "$linux" | grep -Fx 'AI-First-Pri/AI First Pri' >/dev/null
[[ "v$(tar -xOzf "$linux" 'AI-First-Pri/VERSION' | tr -d '\r\n')" == "$tag" ]]
assets=("$desktop" "$desktop.sha256" "$mac" "$mac.sha256" "$linux" "$linux.sha256")

if [[ -f ../apps/desktop/updates/public.pem ]]; then
  test -s ../update-assets.txt
  updates=()
  while IFS= read -r item; do updates+=("$item"); done < ../update-assets.txt
  assets+=("${updates[@]}")
else
  echo "::warning::No update trust key configured. Only the existing manual downloads will be published."
fi
count=${#assets[@]}
marker="<!-- ai-first-pri:$sha -->"
if [[ -z "$draft" ]]; then
  [[ "${PUBLISH_BETA:-false}" != true ]]
  # Use the creation response directly. Listing releases immediately after
  # creation may return an older page without the draft.
  draft=$(gh api --method POST "$api" -f tag_name="$tag" -f target_commitish="$sha" \
    -F draft=true -F prerelease=true -f name="AI First Pri $tag · Beta · Windows x64 + macOS arm64 + Linux x64" -f body="$marker")
fi
if ! jq -e --arg sha "$sha" --arg tag "$tag" \
    '.draft and .prerelease and .target_commitish == $sha and .tag_name == $tag' <<< "$draft" >/dev/null; then
  echo "Expected a prerelease draft for $tag at $sha" >&2
  exit 1
fi
release="$api/$(jq -er .id <<< "$draft")"
jq -e --arg marker "$marker" '(.body // "") | startswith($marker)' <<< "$draft" >/dev/null
keep_draft=true
if [[ "${PUBLISH_BETA:-false}" == true ]]; then
  keep_draft=false
else
  gh release upload "$tag" "${assets[@]}" --clobber
fi
for attempt in 1 2 3 4; do
  snapshot=$(gh api "$release")
  if jq -e --argjson count "$count" '(.assets | length)==$count and all(.assets[]; .state=="uploaded" and .digest!=null)' <<< "$snapshot" >/dev/null; then
    break
  fi
  sleep "$attempt"
done
jq -e --argjson count "$count" --arg sha "$sha" '.draft and .prerelease and .target_commitish == $sha and (.assets|length)==$count' <<< "$snapshot" >/dev/null
for asset in "${assets[@]}"; do
  digest=$(sha256sum "$asset" | cut -d' ' -f1)
  jq -e --arg name "$asset" --arg hash "sha256:$digest" \
    '.assets[] | select(.name==$name and .digest==$hash and .state=="uploaded")' <<< "$snapshot" >/dev/null
done
body=$(printf '%s\n\n' "$marker"; cat "$notes")
# Keep the explicit version when editing a draft (GitHub also uses an
# internal untagged-* slug for its private URL).
updated=$(gh api --method PATCH "$release" -f tag_name="$tag" -f target_commitish="$sha" \
  -f body="$body" -F draft="$keep_draft" -F prerelease=true)
jq -er --arg tag "$tag" --argjson draft "$keep_draft" \
  'select(.tag_name==$tag and .draft==$draft and .prerelease) | .html_url' <<< "$updated"
if [[ "$keep_draft" == true ]]; then
  echo "Draft ready. To publish this Beta, run the workflow on $tag with publish_beta enabled." >> "$GITHUB_STEP_SUMMARY"
fi
