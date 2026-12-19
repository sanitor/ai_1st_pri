#!/bin/bash
# Called only on a version tag after all three CI jobs have succeeded.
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
desktop="AI-1st-Pri-3D-$tag-Windows-x64.zip"
legacy="AI-1st-Pri-Legacy-$tag-Windows-x64.zip"
dmg="AI-1st-Pri-Legacy-$tag-macOS-universal.dmg"
cd dist
# PowerShell writes CRLF. Compare the full checksum line including its filename.
windows=()
for zip in "$desktop" "$legacy"; do
  [[ "$(shasum -a 256 "$zip")" == "$(tr -d '\r' < "$zip.sha256")" ]]
  unzip -tq "$zip"
  windows+=("$zip" "$zip.sha256")
done
unzip -Z1 "$desktop" | grep -Fx 'AI-1st-Pri.exe' >/dev/null
unzip -Z1 "$legacy" | grep -Fx 'ai_1st_school_overlay.exe' >/dev/null
assets=("${windows[@]}" "$dmg" "$dmg.sha256")

marker="<!-- desktop-ci-ad-hoc:$sha -->"
if [[ -z "$draft" ]]; then
  # Use the creation response directly. Listing releases immediately after
  # creation may return an older page without the draft.
  draft=$(gh api --method POST "$api" -f tag_name="$tag" -f target_commitish="$sha" \
    -F draft=true -F prerelease=true -f name="AI 一小 $tag · 3D Windows + Legacy Windows/macOS Alpha" -f body="$marker")
fi
if ! jq -e --arg sha "$sha" --arg tag "$tag" \
    '.draft and .prerelease and .target_commitish == $sha and .tag_name == $tag' <<< "$draft" >/dev/null; then
  echo "Expected a prerelease draft for $tag at $sha" >&2
  exit 1
fi
release="$api/$(jq -er .id <<< "$draft")"
keep_draft=false
if jq -e --arg marker "$marker" '(.body // "") | startswith($marker)' <<< "$draft" >/dev/null; then
  # A cloud release always uses fresh artifacts from this run.
  ../scripts/verify-macos.sh "$tag" --ad-hoc
  signing='macOS · 仅使用 ad hoc 签名，没有 Apple 开发者身份认证，未经公证。Ad hoc signature only, no verified developer identity or notarization.'
  if [[ "${PUBLISH_AD_HOC_ALPHA:-false}" != true ]]; then keep_draft=true; fi
  gh release upload "$tag" "$dmg" "$dmg.sha256" --clobber
else
  # A manually staged draft requires the pinned certificate. Never downgrade it.
  marker=''
  for asset in "$dmg" "$dmg.sha256"; do
    id=$(jq -er --arg name "$asset" '.assets[] | select(.name==$name) | .id' <<< "$draft")
    gh api -H 'Accept: application/octet-stream' "$api/assets/$id" > "$asset"
  done
  ../scripts/verify-macos.sh "$tag"
  signing='macOS · Apple Development 签名，未经公证。Signed with Apple Development, not notarized.'
fi
gh release upload "$tag" "${windows[@]}" --clobber
for attempt in 1 2 3 4; do
  snapshot=$(gh api "$release")
  if jq -e '(.assets | length)==6 and all(.assets[]; .state=="uploaded" and .digest!=null)' <<< "$snapshot" >/dev/null; then
    break
  fi
  sleep "$attempt"
done
jq -e --arg sha "$sha" '.draft and .prerelease and .target_commitish == $sha and (.assets|length)==6' <<< "$snapshot" >/dev/null
for asset in "${assets[@]}"; do
  digest=$(shasum -a 256 "$asset" | cut -d' ' -f1)
  jq -e --arg name "$asset" --arg hash "sha256:$digest" \
    '.assets[] | select(.name==$name and .digest==$hash and .state=="uploaded")' <<< "$snapshot" >/dev/null
done
body=$(printf '%s\n> %s\n\n' "$marker" "$signing"; cat "$notes")
# Keep the explicit version when editing a draft (GitHub also uses an
# internal untagged-* slug for its private URL).
updated=$(gh api --method PATCH "$release" -f tag_name="$tag" -f target_commitish="$sha" \
  -f body="$body" -F draft="$keep_draft" -F prerelease=true)
jq -er --arg tag "$tag" --argjson draft "$keep_draft" \
  'select(.tag_name==$tag and .draft==$draft and .prerelease) | .html_url' <<< "$updated"
if [[ "$keep_draft" == true ]]; then
  echo "Draft ready. To publish this Alpha, run the workflow on $tag with publish_ad_hoc_alpha enabled." >> "$GITHUB_STEP_SUMMARY"
fi
