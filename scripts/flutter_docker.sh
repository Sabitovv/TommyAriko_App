#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${FLUTTER_DOCKER_IMAGE:-ghcr.io/cirruslabs/flutter:stable}"
PUB_CACHE_DIR="$ROOT_DIR/.flutter_pub_cache"

mkdir -p "$PUB_CACHE_DIR"

tty_args=()
if [[ -t 0 && -t 1 ]]; then
  tty_args=(-it)
fi

cleanup() {
  docker run --rm \
    -v "$ROOT_DIR/mobile:/app" \
    -v "$PUB_CACHE_DIR:/pub-cache" \
    "$IMAGE" \
    chown -R "$(id -u):$(id -g)" /app /pub-cache >/dev/null 2>&1 || true
}

trap cleanup EXIT

docker run --rm \
  "${tty_args[@]}" \
  --network host \
  -e PUB_CACHE=/pub-cache \
  -v "$ROOT_DIR/mobile:/app" \
  -v "$PUB_CACHE_DIR:/pub-cache" \
  -w /app \
  "$IMAGE" \
  flutter \
  "$@"
