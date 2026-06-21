#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

echo "Building API image without pulling Docker Hub metadata..."
docker compose build --pull=false api

echo "Starting PostgreSQL and API from local images..."
docker compose up -d --no-build

echo
echo "Backend is starting. Open:"
echo "- API health: http://localhost:8000/health"
echo "- Swagger:    http://localhost:8000/docs"
echo "- Admin:      http://localhost:8000/admin/login"
