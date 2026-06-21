#!/usr/bin/env bash
set -euo pipefail

container_ids="$(
  docker ps \
    --filter "ancestor=ghcr.io/cirruslabs/flutter:stable" \
    --format '{{.ID}}'
)"

if [[ -n "$container_ids" ]]; then
  echo "$container_ids" | xargs docker stop
fi

pkill -f '/sdks/flutter/.+flutter_tools.snapshot run -d web-server' 2>/dev/null || true

if [[ -z "$container_ids" ]]; then
  echo "No Tommy Ariko Flutter web preview containers were running."
else
  echo "Stopped Tommy Ariko Flutter web preview."
fi
