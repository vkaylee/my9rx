#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export RELEASE_TAG=v1.2.3 RELEASE_COMMIT=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa IMAGE_DIGEST=sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb IMAGE_REVISION=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa IMAGE_SOURCE=https://github.com/yanstd888/9routerx
run() { bash scripts/decide.sh "$work/machines.json"; }
expect_fail() { if run >/dev/null 2>&1; then printf '%s\n' "Expected failure: $1" >&2; exit 1; fi; }
printf '[]\n' > "$work/machines.json"
[[ $(run) == bootstrap ]]
jq -n --arg tag "$RELEASE_TAG" --arg commit "$RELEASE_COMMIT" --arg digest "$IMAGE_DIGEST" '[{state:"started", checks:[{status:"passing"}], image_ref:{digest:$digest,labels:{"org.opencontainers.image.revision":$commit,"org.opencontainers.image.source":"https://github.com/yanstd888/9routerx"}}, config:{env:{ROUTERX_RELEASE_TAG:$tag, ROUTERX_RELEASE_COMMIT:$commit, ROUTERX_IMAGE_DIGEST:$digest}}}]' > "$work/machines.json"
[[ $(run) == unchanged ]]
RELEASE_TAG=v1.2.4
[[ $(run) == upgrade ]]
RELEASE_TAG=v1.2.2
expect_fail downgrade
RELEASE_TAG=v1.2.3 IMAGE_REVISION=cccccccccccccccccccccccccccccccccccccccc
expect_fail revision
IMAGE_REVISION=$RELEASE_COMMIT IMAGE_DIGEST=sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
expect_fail mutable_image
IMAGE_DIGEST=sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
jq '.[0].checks[0].status = "critical"' "$work/machines.json" > "$work/invalid.json"
mv "$work/invalid.json" "$work/machines.json"
[[ $(run) == unchanged ]]
jq '.[0].checks[0].status = "passing" | .[0].image_ref.digest = "sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd"' "$work/machines.json" > "$work/invalid.json"
mv "$work/invalid.json" "$work/machines.json"
expect_fail running_digest_mismatch
printf '[{},{}]\n' > "$work/machines.json"
expect_fail multiple_machines
printf 'not json\n' > "$work/machines.json"
expect_fail invalid_json
printf '%s\n' 'release decision tests passed'
