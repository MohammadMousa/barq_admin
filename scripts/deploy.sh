#!/usr/bin/env bash
# Builds the dashboard and serves it on http://localhost:5001
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build web --release --no-web-resources-cdn
docker compose up -d --build
