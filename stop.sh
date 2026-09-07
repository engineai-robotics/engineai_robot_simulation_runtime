#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
cd "${script_dir}"

compose_cmd() {
  if docker compose version >/dev/null 2>&1; then
    docker compose "$@"
  elif command -v docker-compose >/dev/null 2>&1; then
    docker-compose "$@"
  else
    echo "[ERROR] docker compose or docker-compose is required." >&2
    exit 1
  fi
}

if [ ! -f .env ]; then
  echo "[ERROR] Missing .env. Run ./init.sh first." >&2
  exit 1
fi

set -a
source ./.env
set +a

echo "[INFO] Stopping simulation containers..."
compose_cmd -f docker-compose.yml down
compose_cmd -f docker-compose.yml ps
echo "[INFO] Simulation containers are stopped."
