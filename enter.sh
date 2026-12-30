#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
cd "${script_dir}"

service="${1:-motion_control}"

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

case "${service}" in
  motion_control)
    container_name="engineai_motion_control"
    ;;
  mujoco)
    container_name="engineai_mujoco"
    ;;
  *)
    echo "[ERROR] Unknown service: ${service}" >&2
    echo "[INFO] Usage: ./enter.sh [motion_control|mujoco]" >&2
    exit 1
    ;;
esac

if ! command -v docker >/dev/null 2>&1; then
  echo "[ERROR] Docker is required." >&2
  exit 1
fi

if ! docker inspect "${container_name}" >/dev/null 2>&1; then
  echo "[ERROR] Container not found: ${container_name}" >&2
  echo "[INFO] Start containers first: ./run.sh" >&2
  exit 1
fi

running_state="$(docker inspect -f '{{.State.Running}}' "${container_name}")"
if [ "${running_state}" != "true" ]; then
  echo "[ERROR] Container is not running: ${container_name}" >&2
  echo "[INFO] Start containers first: ./run.sh" >&2
  exit 1
fi

host_user="$(id -un)"
host_uid="$(id -u)"
host_gid="$(id -g)"
host_group="$(id -gn)"
host_home="${HOME:-/tmp/engineai_home}"
host_display="${DISPLAY:-:0}"

if [ -z "${LOCAL_IMAGE:-}" ]; then
  echo "[ERROR] LOCAL_IMAGE is empty. Run ./init.sh first." >&2
  exit 1
fi

# Allow local docker clients to talk to the host X server.
if command -v xhost >/dev/null 2>&1; then
  xhost +local: >/dev/null 2>&1 || true
fi

echo "[INFO] Entering ${container_name} as ${host_user} (${host_uid}:${host_gid})"
echo "[INFO] Runtime image: ${LOCAL_IMAGE}"
echo "[INFO] DISPLAY=${host_display}"

docker exec \
  -u 0:0 \
  -e HOST_USER="${host_user}" \
  -e HOST_UID="${host_uid}" \
  -e HOST_GID="${host_gid}" \
  -e HOST_GROUP="${host_group}" \
  -e HOST_HOME="${host_home}" \
  -it "${container_name}" \
  bash -lc '
    set -e

    if ! getent group "${HOST_GID}" >/dev/null 2>&1; then
      echo "${HOST_GROUP}:x:${HOST_GID}:" >> /etc/group
    fi

    if ! getent passwd "${HOST_UID}" >/dev/null 2>&1; then
      echo "${HOST_USER}:x:${HOST_UID}:${HOST_GID}:${HOST_USER}:${HOST_HOME}:/bin/bash" >> /etc/passwd
    fi

    mkdir -p "${HOST_HOME}" || true
    chown "${HOST_UID}:${HOST_GID}" "${HOST_HOME}" || true
  '

docker exec \
  -u "${host_uid}:${host_gid}" \
  -e HOME="${host_home}" \
  -e USER="${host_user}" \
  -e LOGNAME="${host_user}" \
  -e DISPLAY="${host_display}" \
  -e QT_X11_NO_MITSHM=1 \
  -e RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_cyclonedds_cpp}" \
  -e ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-69}" \
  -e ROS_LOCALHOST_ONLY="${ROS_LOCALHOST_ONLY:-1}" \
  -it "${container_name}" \
  bash -lc '
    set -e
    source /opt/ros/humble/setup.bash
    source /apps/engineai_robotics/ros2_ws/install/local_setup.bash
    cd /apps/engineai_robotics
    export DISPLAY="${DISPLAY:-:0}"
    export QT_X11_NO_MITSHM=1
    export RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_cyclonedds_cpp}"
    export ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-69}"
    export ROS_LOCALHOST_ONLY="${ROS_LOCALHOST_ONLY:-1}"
    exec bash -l
  '
