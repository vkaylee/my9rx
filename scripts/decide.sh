#!/usr/bin/env bash
set -euo pipefail

# ponytail: Supports one amd64 Machine; add explicit multi-Machine reconciliation before scaling.
release_tag=${RELEASE_TAG:?}
release_commit=${RELEASE_COMMIT:?}
image_digest=${IMAGE_DIGEST:?}
image_revision=${IMAGE_REVISION:?}
image_source=${IMAGE_SOURCE:?}
machines_file=${1:?machine JSON file required}

[[ "$release_tag" =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || { printf '%s\n' 'Unsupported release tag' >&2; exit 1; }
[[ "$release_commit" =~ ^[0-9a-f]{40}$ && "$image_digest" =~ ^sha256:[0-9a-f]{64}$ ]] || { printf '%s\n' 'Invalid commit or digest' >&2; exit 1; }
[[ "$image_revision" == "$release_commit" && "$image_source" == 'https://github.com/yanstd888/9routerx' ]] || { printf '%s\n' 'Image source or revision does not match tag' >&2; exit 1; }
jq -e 'type == "array" and length <= 1' "$machines_file" >/dev/null || { printf '%s\n' 'Expected at most one Fly Machine' >&2; exit 1; }
if jq -e 'length == 0' "$machines_file" >/dev/null; then
  printf '%s\n' bootstrap
  exit
fi

jq -e '.[0] | .state == "started" and (.image_ref.digest | type == "string") and (.config.env.ROUTERX_RELEASE_TAG | type == "string" and length > 0) and (.config.env.ROUTERX_RELEASE_COMMIT | type == "string" and length > 0) and (.config.env.ROUTERX_IMAGE_DIGEST | type == "string" and length > 0)' "$machines_file" >/dev/null || { printf '%s\n' 'Machine state or deployment metadata unavailable; manual reconciliation required' >&2; exit 1; }
old_tag=$(jq -r '.[0].config.env.ROUTERX_RELEASE_TAG' "$machines_file")
old_commit=$(jq -r '.[0].config.env.ROUTERX_RELEASE_COMMIT' "$machines_file")
old_digest=$(jq -r '.[0].config.env.ROUTERX_IMAGE_DIGEST' "$machines_file")
running_digest=$(jq -r '.[0].image_ref.digest' "$machines_file")
[[ "$old_tag" =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ && "$old_commit" =~ ^[0-9a-f]{40}$ && "$old_digest" =~ ^sha256:[0-9a-f]{64}$ && "$running_digest" == "$old_digest" ]] || { printf '%s\n' 'Invalid or inconsistent deployed metadata; manual reconciliation required' >&2; exit 1; }
jq -e --arg commit "$old_commit" '.[0].image_ref.labels["org.opencontainers.image.revision"] == $commit and .[0].image_ref.labels["org.opencontainers.image.source"] == "https://github.com/yanstd888/9routerx"' "$machines_file" >/dev/null || { printf '%s\n' 'Running image labels do not match deployed metadata' >&2; exit 1; }
if [[ "$old_tag" == "$release_tag" ]]; then
  [[ "$old_commit" == "$release_commit" && "$old_digest" == "$image_digest" ]] || { printf '%s\n' 'Release tag, commit or image changed; manual review required' >&2; exit 1; }
  printf '%s\n' unchanged
else
  [[ "$(printf '%s\n%s\n' "$old_tag" "$release_tag" | sort -V | tail -n 1)" == "$release_tag" ]] || { printf '%s\n' 'Refusing automatic downgrade' >&2; exit 1; }
  printf '%s\n' upgrade
fi
