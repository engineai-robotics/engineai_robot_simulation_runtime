#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
cd "${script_dir}"

DEFAULT_REPOSITORY="ghcr.io/engineai-robotics/engineai_robotics_sim_runtime"

usage() {
  cat <<'EOF'
Usage: ./init.sh [--repository <image-repository>] [--suffix abc]

Pull the sim runtime image. One image contains pm01, t800, and t800pro;
switch robots with ./run.sh [robot] without re-init.

  ./init.sh                         pull :latest
  ./init.sh --repository registry.example.com/org/image
  ./init.sh --suffix abc            pull :abc-latest

Options:
  --repository       Full image repository path. Overrides IMAGE_REPOSITORY in .env.
  --suffix           Test tag prefix (example: abc). Never pulls unprefixed latest.
  -h, --help         Show this help
EOF
}

validate_name_part() {
  local value="$1"
  local field_name="$2"
  if [ -z "${value}" ]; then
    return 0
  fi
  if [[ ! "${value}" =~ ^[a-z0-9][a-z0-9_.-]*$ ]]; then
    echo "[ERROR] ${field_name} must start with a lowercase letter or digit: ${value}" >&2
    exit 1
  fi
}

is_placeholder() {
  [[ "${1:-}" == __*__ ]]
}

write_env_file() {
  local target="$1"
  cat > "${target}" <<EOF
# Image
IMAGE_REPOSITORY=${image_repository}
PACKAGE_SUFFIX=${package_suffix}
LOCAL_IMAGE=${local_image}

# Run preferences
DEFAULT_ROBOT=${default_robot}
RMW_IMPLEMENTATION=${rmw_implementation}
ROS_DOMAIN_ID=${ros_domain_id}
ROS_LOCALHOST_ONLY=${ros_localhost_only}
ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT=${gamepad_port}
ENGINEAI_MUJOCO_GAMEPAD_PANEL=${gamepad_panel}
EOF
}

# Enable or clear "gpus: all" under the mujoco service in docker-compose.yml.
configure_mujoco_gpus() {
  local enable="$1"
  local compose="docker-compose.yml"
  if [ ! -f "${compose}" ]; then
    echo "[ERROR] Missing ${compose}" >&2
    exit 1
  fi

  local tmp
  tmp="$(mktemp)"
  awk -v enable="${enable}" '
    BEGIN { in_mujoco = 0 }
    /^  [a-z_][a-z0-9_]*:/ {
      if ($0 ~ /^  mujoco:/) in_mujoco = 1
      else in_mujoco = 0
      print
      next
    }
    in_mujoco && /^[[:space:]]+gpus:[[:space:]]/ { next }
    in_mujoco && /^[[:space:]]+user:/ {
      print
      if (enable == "y") print "    gpus: all"
      next
    }
    { print }
  ' "${compose}" > "${tmp}"
  mv "${tmp}" "${compose}"

  if [ "${enable}" = "y" ]; then
    echo "[INFO] Enabled NVIDIA GPU for mujoco (gpus: all)"
  else
    echo "[INFO] Cleared NVIDIA GPU config from mujoco"
  fi
}

package_suffix=""
repository_override=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --repository)
      [ "$#" -ge 2 ] || { echo "[ERROR] --repository requires a value" >&2; exit 1; }
      repository_override="$2"
      shift 2
      ;;
    --suffix|--package-suffix)
      [ "$#" -ge 2 ] || { echo "[ERROR] $1 requires a value" >&2; exit 1; }
      package_suffix="$2"
      shift 2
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

if ! command -v docker >/dev/null 2>&1; then
  echo "[ERROR] Docker is required. Please install Docker first." >&2
  exit 1
fi

if [ ! -f .env ]; then
  cp .env.example .env
  echo "[INFO] Created .env from .env.example"
fi

read -rp "Use nvidia gpu? (y/n):" nvidia_gpu_available
if [ "${nvidia_gpu_available}" = "y" ]; then
  configure_mujoco_gpus "y"
else
  configure_mujoco_gpus "n"
fi

set -a
# shellcheck disable=SC1091
source ./.env
set +a

default_robot="${DEFAULT_ROBOT:-pm01}"
rmw_implementation="${RMW_IMPLEMENTATION:-rmw_cyclonedds_cpp}"
ros_domain_id="${ROS_DOMAIN_ID:-69}"
ros_localhost_only="${ROS_LOCALHOST_ONLY:-1}"
gamepad_port="${ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT:-17667}"
gamepad_panel="${ENGINEAI_MUJOCO_GAMEPAD_PANEL:-collapsed}"
image_repository="${IMAGE_REPOSITORY:-${DEFAULT_REPOSITORY}}"

if is_placeholder "${default_robot}"; then default_robot="pm01"; fi
if is_placeholder "${image_repository}"; then image_repository="${DEFAULT_REPOSITORY}"; fi
if [ -z "${default_robot}" ]; then default_robot="pm01"; fi
if [ -z "${image_repository}" ]; then image_repository="${DEFAULT_REPOSITORY}"; fi
if [ -n "${repository_override}" ]; then image_repository="${repository_override}"; fi

validate_name_part "${package_suffix}" "suffix"

if [ -n "${package_suffix}" ]; then
  image_tag="${package_suffix}-latest"
else
  image_tag="latest"
fi

local_image="${image_repository}:${image_tag}"

echo "[INFO] Pulling ${local_image}"
if ! docker pull "${local_image}"; then
  registry_host="${image_repository%%/*}"
  echo "[ERROR] docker pull failed. Check the image path or try: docker login ${registry_host}" >&2
  exit 1
fi

write_env_file ".env"

echo "[INFO] Environment is ready."
echo "[INFO] Image: ${local_image}"
echo "[INFO] Start with: ./run.sh [pm01|t800|t800pro]  (default: ${default_robot})"
echo "[INFO] Switching robots does not require re-init."
