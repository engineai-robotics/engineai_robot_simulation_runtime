#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
cd "${script_dir}"

usage() {
  cat <<'EOF'
Usage: ./clear.sh [--images] [-y]

Stops containers and removes local images for IMAGE_REPOSITORY / IMAGE_BASE_NAME.

Options:
  --images    Remove local Docker images for the sim runtime repository
  -y          Skip confirmation prompt
  -h, --help  Show this help
EOF
}

assume_yes=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --images)
      # Kept so existing callers still work; image cleanup is the only action.
      shift
      ;;
    -y|--yes)
      assume_yes=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "[ERROR] Unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

image_repository="ghcr.io/engineai-robotics/engineai_robotics_sim_runtime"
image_base_name="engineai_robotics_sim_runtime"
if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  source ./.env
  set +a
  image_repository="${IMAGE_REPOSITORY:-${image_repository}}"
  image_base_name="${IMAGE_BASE_NAME:-${image_base_name}}"
fi

echo "[INFO] IMAGE_REPOSITORY: ${image_repository}"

if [ "${assume_yes}" -ne 1 ]; then
  read -r -p "Proceed with cleanup? [y/N] " reply
  case "${reply}" in
    y|Y|yes|YES) ;;
    *)
      echo "[INFO] Aborted."
      exit 0
      ;;
  esac
fi

if [ -f .env ] && [ -f docker-compose.yml ] && [ -x ./stop.sh ]; then
  echo "[INFO] Stopping simulation containers..."
  ./stop.sh || true
fi

if ! command -v docker >/dev/null 2>&1; then
  echo "[WARN] Docker not found; skipping image cleanup."
else
  mapfile -t image_ids < <(
    docker images --format '{{.Repository}}:{{.Tag}} {{.ID}}' \
      | awk -v repo="${image_repository}" -v base="${image_base_name}" '
          $1 ~ ("^" repo ":") || $1 ~ ("^" base "(:|$)") || $1 ~ ("^" base "_") { print $2 }
        ' \
      | sort -u
  )
  if [ "${#image_ids[@]}" -eq 0 ]; then
    echo "[INFO] No local images matching ${image_repository} or ${image_base_name}*."
  else
    echo "[INFO] Removing ${#image_ids[@]} image layer(s)..."
    docker rmi -f "${image_ids[@]}" || true
  fi
fi

echo "[INFO] Cleanup finished."
