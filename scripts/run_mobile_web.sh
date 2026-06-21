#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WEB_PORT="${WEB_PORT:-8080}"
API_BASE_URL="${API_BASE_URL:-http://localhost:8000}"

is_port_free() {
  python3 - "$1" <<'PY'
import socket
import sys

port = int(sys.argv[1])
sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
try:
    sock.bind(("0.0.0.0", port))
except OSError:
    sys.exit(1)
finally:
    sock.close()
PY
}

if [[ "${WEB_PORT_AUTO:-1}" != "0" ]]; then
  requested_port="$WEB_PORT"
  while ! is_port_free "$WEB_PORT"; do
    WEB_PORT="$((WEB_PORT + 1))"
  done

  if [[ "$WEB_PORT" != "$requested_port" ]]; then
    echo "Port $requested_port is busy; using http://localhost:$WEB_PORT instead."
  fi
fi

echo "Starting Tommy Ariko mobile preview at http://localhost:$WEB_PORT"

"$ROOT_DIR/scripts/flutter_docker.sh" pub get
"$ROOT_DIR/scripts/flutter_docker.sh" run \
  -d web-server \
  --web-hostname=0.0.0.0 \
  --web-port="$WEB_PORT" \
  --dart-define=API_BASE_URL="$API_BASE_URL"
