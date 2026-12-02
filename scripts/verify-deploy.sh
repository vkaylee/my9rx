#!/usr/bin/env bash
set -euo pipefail
: "${FLY_APP:?}" "${RELEASE_TAG:?}" "${RELEASE_COMMIT:?}" "${IMAGE_DIGEST:?}"
machines=$(mktemp)
trap 'rm -f "$machines"' EXIT
for attempt in {1..12}; do
  flyctl machine list --app "$FLY_APP" --json > "$machines"
  export IMAGE_REVISION=$RELEASE_COMMIT IMAGE_SOURCE=https://github.com/yanstd888/9routerx
  if [[ $(bash scripts/decide.sh "$machines" 2>/dev/null || true) == unchanged ]] && jq -e '.[0].checks | type == "array" and length > 0 and all(.[]; .status == "passing")' "$machines" >/dev/null; then
    printf '%s\n' 'Deployed Machine matches release and passes health checks'
    exit 0
  fi
  if (( attempt < 12 )); then sleep 10; fi
done
printf '%s\n' 'Deployment not verified; manual reconciliation required' >&2
exit 1
