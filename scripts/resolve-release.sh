#!/usr/bin/env bash
set -euo pipefail
: "${GITHUB_OUTPUT:?}"
api=https://api.github.com/repos/yanstd888/9routerx
repo=ghcr.io/yanstd888/9routerx
headers=(-H 'Accept: application/vnd.github+json' -H 'X-GitHub-Api-Version: 2022-11-28')
if [[ -n ${GH_TOKEN:-} ]]; then headers+=(-H "Authorization: Bearer $GH_TOKEN"); fi
get() { curl --fail --silent --show-error --retry 3 "${headers[@]}" "$1"; }
release=$(get "$api/releases/latest")
tag=$(jq -er 'select(.draft == false and .prerelease == false) | .tag_name | strings' <<< "$release")
[[ "$tag" =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || { printf '%s\n' 'Unsupported stable release tag' >&2; exit 1; }
object=$(get "$api/git/ref/tags/$tag")
type=$(jq -er '.object.type' <<< "$object")
commit=$(jq -er '.object.sha' <<< "$object")
if [[ "$type" == tag ]]; then
  object=$(get "$api/git/tags/$commit")
  type=$(jq -er '.object.type' <<< "$object")
  commit=$(jq -er '.object.sha' <<< "$object")
fi
[[ "$type" == commit && "$commit" =~ ^[0-9a-f]{40}$ ]] || { printf '%s\n' 'Release tag does not resolve to a commit' >&2; exit 1; }
manifest=$(docker buildx imagetools inspect "$repo:${tag#v}" --format '{{json .Manifest}}')
digest=$(jq -er '[.manifests[] | select(.platform.os == "linux" and .platform.architecture == "amd64") | .digest] | select(length == 1) | .[0]' <<< "$manifest")
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || { printf '%s\n' 'Invalid amd64 image digest' >&2; exit 1; }
image=$(docker buildx imagetools inspect "$repo@$digest" --format '{{json .Image}}')
revision=$(jq -er '.config.Labels["org.opencontainers.image.revision"]' <<< "$image")
source=$(jq -er '.config.Labels["org.opencontainers.image.source"]' <<< "$image")
[[ "$revision" == "$commit" && "$source" == 'https://github.com/yanstd888/9routerx' ]] || { printf '%s\n' 'Image metadata does not match release commit' >&2; exit 1; }
printf 'tag=%s\ncommit=%s\ndigest=%s\nimage=%s@%s\n' "$tag" "$commit" "$digest" "$repo" "$digest" >> "$GITHUB_OUTPUT"
