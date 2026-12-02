#!/usr/bin/env bash
set -euo pipefail
: "${FLY_APP:?}" "${GITHUB_OUTPUT:?}" "${RELEASE_TAG:?}" "${RELEASE_COMMIT:?}" "${IMAGE_DIGEST:?}"
[[ "$FLY_APP" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ && "$FLY_APP" != replace-with-your-fly-app ]] || { printf '%s\n' 'Set FLY_APP to the actual Fly app name' >&2; exit 1; }
machines=$(mktemp)
trap 'rm -f "$machines"' EXIT
flyctl machine list --app "$FLY_APP" --json > "$machines"
export IMAGE_REVISION=$RELEASE_COMMIT IMAGE_SOURCE=https://github.com/yanstd888/9routerx
decision=$(bash scripts/decide.sh "$machines")
printf 'decision=%s\n' "$decision" >> "$GITHUB_OUTPUT"
printf 'Decision: %s\n' "$decision"
