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

if (( $# > 1 )); then
  echo "Usage: ./run.sh [robot]" >&2
  exit 2
fi

if [ ! -f .env ]; then
  echo "[ERROR] Missing .env. Run ./init.sh first." >&2
  exit 1
fi

# Do not inherit host-shell ROS discovery knobs (e.g. setup_host_ros_env sets
# ROS_LOCALHOST_ONLY=0). Prefer .env, then sim defaults.
unset ROS_DOMAIN_ID ROS_LOCALHOST_ONLY RMW_IMPLEMENTATION CYCLONEDDS_URI || true

set -a
# shellcheck disable=SC1091
source ./.env
set +a

export RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_cyclonedds_cpp}"
export ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-69}"
export ROS_LOCALHOST_ONLY="${ROS_LOCALHOST_ONLY:-1}"

if [ -z "${LOCAL_IMAGE:-}" ]; then
  echo "[ERROR] LOCAL_IMAGE is empty. Run ./init.sh first." >&2
  exit 1
fi

# Priority: CLI > DEFAULT_ROBOT > pm01. pm01 is the user-facing name for pm_v2.
requested_robot="${1:-${DEFAULT_ROBOT:-pm01}}"
if [ -z "${requested_robot}" ]; then
  requested_robot="pm01"
fi
case "${requested_robot}" in
  pm01) robot_name="pm_v2" ;;
  *_parallel|*_serial)
    echo "[ERROR] Unsupported robot alias '${requested_robot}'. Use ./run.sh [pm01|t800|t800pro]." >&2
    exit 2
    ;;
  *) robot_name="${requested_robot}" ;;
esac
export ROBOT_NAME="${robot_name}"
export HOST_UID="$(id -u)"
export HOST_GID="$(id -g)"
export ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT="${ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT:-17667}"
if [[ ! "${ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT}" =~ ^0*([1-9][0-9]{0,4})$ ]] ||
   (( BASH_REMATCH[1] > 65535 )); then
  echo "[ERROR] ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT must be an integer from 1 to 65535." >&2
  exit 1
fi
export ENGINEAI_MUJOCO_GAMEPAD_PANEL="${ENGINEAI_MUJOCO_GAMEPAD_PANEL:-collapsed}"
export LOCAL_IMAGE
export DISPLAY="${DISPLAY:-:0}"
export QT_X11_NO_MITSHM=1

# Allow containers (host network) to connect to the host X display.
if command -v xhost >/dev/null 2>&1; then
  xhost +local: >/dev/null 2>&1 || true
fi

compose_files=(-f docker-compose.yml)
if [ -f docker-compose.override.yml ]; then
  compose_files+=(-f docker-compose.override.yml)
  echo "[INFO] Merging docker-compose.override.yml"
fi

echo "[INFO] Starting simulation for robot: ${requested_robot}"
echo "[INFO] Using local image: ${LOCAL_IMAGE}"
echo "[INFO] DISPLAY=${DISPLAY}"
echo "[INFO] RMW_IMPLEMENTATION=${RMW_IMPLEMENTATION} ROS_DOMAIN_ID=${ROS_DOMAIN_ID} ROS_LOCALHOST_ONLY=${ROS_LOCALHOST_ONLY}"
compose_cmd "${compose_files[@]}" up -d
compose_cmd "${compose_files[@]}" ps

echo "[INFO] Simulation is starting."
echo "[INFO] Logs: docker compose logs -f"
echo "[INFO] Stop: ./stop.sh"
echo "[INFO] In MuJoCo, press F9 to show Virtual Gamepad controls, then select Connect and Enable."
