# EngineAI Robotics Simulation Runtime

English | [简体中文](./README_CN.md)

This repository uses Docker Compose to start motion control and MuJoCo simulation with an integrated Virtual Gamepad. Applications are distributed as a ready-to-run image. One image includes `pm01`, `t800`, and `t800pro`. Switch robots with `./run.sh [robot]`; you do not need to run init again.

---

## Part 1: Quick Start and Tutorials

### 1. Environment Setup

#### 1.1 Host Requirements

Before you start, prepare:

- A Linux x86_64 host; Ubuntu 22.04 is recommended
- Docker Engine
- Docker Compose v2 (`docker compose`) or v1 (`docker-compose`)
- A Linux graphical desktop and a valid `DISPLAY`, used to show the MuJoCo window
- Enough disk space for the local Docker image

This document uses Compose v2 commands throughout. If you only have Compose v1, replace `docker compose` with `docker-compose` in the examples. The repository scripts detect both versions automatically.

#### 1.2 Install Dependencies

Install Docker Engine and Docker Compose by following the official Docker documentation. Debian/Ubuntu users also need:

```bash
sudo apt-get update
sudo apt-get install -y curl python3 x11-xserver-utils ca-certificates
```

Confirm that Docker and the graphical environment are available:

```bash
docker version
docker compose version
echo "$DISPLAY"
```

The current user should be able to run Docker directly. If `docker version` reports a permission error, follow the Docker install docs to grant non-root access, then log in again.

### 2. Quick Start

#### 2.1 Initialize and Start

> [!IMPORTANT]
> **Keep repository code and Docker image in sync**: Virtual Gamepad is now embedded inside MuJoCo (the standalone `virtual_gamepad` container has been removed). **Existing users must run `git pull` to update this repository before running `./init.sh` to pull the latest image** (see [2.4 Update Code and Image](#24-update-code-and-image)). Do not mix old code with the new image or vice versa.

```bash
./init.sh          # Pull :latest from the default GHCR registry (includes all three robots)
./run.sh           # Default robot: pm01
./run.sh t800      # Switch robots with the same image; no need to init again
```

Confirm that both services are running:

```bash
docker compose ps
```

The MuJoCo window includes the Virtual Gamepad panel.

##### Optional: Enable NVIDIA GPU

`./init.sh` asks whether to enable GPU for MuJoCo. If you choose `y`, the host must already have NVIDIA drivers and NVIDIA Container Toolkit installed:

```bash
nvidia-smi
```

After installing NVIDIA Container Toolkit, configure the NVIDIA runtime for Docker and restart Docker:

```bash
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker
```

Then add `gpus: all` under each service in `docker-compose.yml` that needs a GPU. For example, to enable GPU for MuJoCo:

```yaml
services:
  mujoco:
    gpus: all
    environment:
      - NVIDIA_VISIBLE_DEVICES=all
      - NVIDIA_DRIVER_CAPABILITIES=all
```

If the motion control program also needs a GPU, add the same configuration to the `motion_control` service. After editing, restart:

```bash
./stop.sh
./run.sh
./enter.sh mujoco
# then run nvidia-smi to confirm the container can see the GPU
```

`NVIDIA_DRIVER_CAPABILITIES=all` only declares which driver capabilities may be mounted; it does not enable GPU by itself. You still need Container Toolkit and `gpus: all`. The `gpus` setting requires Docker Compose 2.30.0 or later; check with `docker compose version`. On older Compose, upgrade Compose, or replace `gpus: all` in the service with `runtime: nvidia` and keep the two environment variables above.

The MuJoCo window includes the Virtual Gamepad panel. Time for the first pull and first start depends on the network, image cache, and host performance.

#### 2.2 Operate the Robot

In the MuJoCo window, press **F9** to expand Virtual Gamepad.

1. Enter the simulation target IP and port. On the same host, the defaults are `127.0.0.1` and `17667`.
2. Click **Connect**, then check **Enable** to start sending control data over TCP.
3. Use the on-screen buttons to operate the robot, and watch the motion in the MuJoCo window.

To switch the control target, uncheck **Enable**, enter the target host IP and the TCP port that instance is listening on, click **Reconnect**, then check **Enable** again.

#### 2.3 View Logs and Stop Simulation

```bash
# Follow logs for all services; press Ctrl+C to stop following
docker compose logs -f

# Stop and remove the containers from this run
./stop.sh
```

`stop.sh` does not delete the local image or `.env`. Start again from the same image with:

```bash
./run.sh
```

#### 2.4 Update Code and Image

Repository scripts, Compose configuration, and the container image must match. Update an existing checkout in this order:

```bash
# 1. Stop running containers first
./stop.sh

# 2. Revert local GPU edits made by init.sh so git pull does not conflict
git checkout -- docker-compose.yml

# 3. Pull the latest repository code first, then pull the latest image and refresh .env
git pull
./init.sh

# 4. Start the updated services
./run.sh
```

Notes:
- If you use `docker-compose.override.yml`, remove any `virtual_gamepad` service entries from it before running `./stop.sh` or `./run.sh`.
- If you already ran `git pull` before stopping old containers, run `./stop.sh` (or `docker compose down --remove-orphans`) to clean up the leftover `engineai_virtual_gamepad` container.
- `init.sh` reuses `IMAGE_REPOSITORY` from your existing `.env`; pass `--repository` if you want to switch registries (see [3.1 Initialize](#31-initialize)).

### 3. Scripts and Usage

| Script | Purpose | Common commands |
| --- | --- | --- |
| `init.sh` | `docker pull` the configured image and update `.env` | `./init.sh` |
| `run.sh` | Start both simulation services | `./run.sh [robot]` |
| `enter.sh` | Enter a running container and load ROS 2 | `./enter.sh motion_control` |
| `stop.sh` | Stop and remove both simulation containers | `./stop.sh` |
| `clear.sh` | Stop containers and clean up local images | `./clear.sh` |

#### 3.1 Initialize

```bash
./init.sh                                      # :latest
./init.sh --repository registry.example.com/org/image # Pull from a specified registry
./init.sh --suffix abc                         # :abc-latest (test package; does not pull latest)
```

Default image repository:

```text
ghcr.io/engineai-robotics/engineai_robotics_sim_runtime
```

| Scenario | Command | Tag pulled |
|------|------|------------|
| Release package | `./init.sh` | `latest` |
| Test package | `./init.sh --suffix abc` | `abc-latest` |

Switching robots does not require running init again.

For a local image, copy `.env.example` to `.env` if needed, set `LOCAL_IMAGE=engineai_robotics_sim_runtime:mjui-local` to the actual local tag, and run `./run.sh` directly.

When upgrading from an earlier version, run `git pull` to update this repository before running `./init.sh` to pull the latest image; see [2.4 Update Code and Image](#24-update-code-and-image). To roll back, restore the previous repository revision, image, and local configuration together.

#### 3.2 Start

```bash
./run.sh           # DEFAULT_ROBOT, default pm01
./run.sh pm01
./run.sh t800
./run.sh t800pro
```

This starts:

- `motion_control`: robot motion control
- `mujoco`: MuJoCo simulation and visualization

Robot selection priority: `./run.sh` argument > `DEFAULT_ROBOT` in `.env` > `pm01`.

Optional: map host directories. If you create `docker-compose.override.yml` in the repository root, `./run.sh` and `./stop.sh` merge it with `docker-compose.yml`. Compose appends override `volumes` to the default mounts, so you do not need to edit the repository Compose file.

```yaml
# Example docker-compose.override.yml
services:
  motion_control:
    volumes:
      - ./data:/data
  mujoco:
    volumes:
      - ./data:/data
```

This file is local configuration and should not be committed. If more than one service should see the same directory, add the same volume under each of those services.

#### 3.3 Enter a Container

After the containers are running, open another terminal and run:

```bash
./enter.sh                    # Default: motion_control
./enter.sh motion_control
./enter.sh mujoco
```

`enter.sh` enters the container as the current host user's UID/GID. The working directory is `/apps/engineai_robotics`, and ROS 2 Humble is loaded.

#### 3.4 Stop and Clean Up

To end a simulation session:

```bash
./stop.sh
./clear.sh                    # Stop containers and delete images used by this repository
./clear.sh --images
./clear.sh -y
```

`clear.sh` does not delete `.env`.

### 4. Virtual Gamepad Tutorial

Start both services with `./run.sh`. Press **F9**, click **Connect**, then check **Enable** in the MuJoCo window. The local address is `127.0.0.1`. Set `ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT` in `.env` to use another port for both services.

To request `passive`, `pd_stand` or `rl_basic`, hold **Q+E**, **Q+J** or **Q+K** together, respectively. After a disconnect, click **Reconnect** and enable input again. If the panel reports **Busy**, close the other TCP gamepad client. Unchecking **Enable** or collapsing the panel releases input while the connection stays open.

To debug the connection, run `docker compose logs -f mujoco motion_control`.

### 5. Secondary Development

This repository provides the simulation runtime. For secondary development, see the two repositories below.

#### 5.1 ROS 2 Use Cases

[engineai_ros2_workspace](https://github.com/engineai-robotics/engineai_ros2_workspace) is the ROS 2 workspace for EngineAI robots. It includes ROS 2 interfaces and example code for interface calls and secondary development on ROS 2.

#### 5.2 SDK

[EngineAI Robotics SDK](https://github.com/engineai-robotics/engineai_robotics_sdk) provides C++ and Python interfaces for secondary development, along with examples that can be verified and extended in this simulation environment.

#### 5.3 ROS 2 Tutorial

The simulation environment uses ROS 2 Humble. Simulation containers use **Cyclone DDS** (`rmw_cyclonedds_cpp`) by default. The default ROS settings are `ROS_DOMAIN_ID=69` and `ROS_LOCALHOST_ONLY=1`. The former isolates different ROS 2 domains; the latter limits DDS communication to the local host. Start learning and debugging inside the `motion_control` container, because the custom interfaces required by the current simulation package are already installed there.

##### 5.3.1 Enter the ROS 2 Environment

Start the simulation first, then open a new terminal:

```bash
./enter.sh motion_control

# Confirm the environment is loaded
echo "$ROS_DISTRO"
echo "$ROS_DOMAIN_ID"
echo "$ROS_LOCALHOST_ONLY"
```

These should print `humble`, `69`, and `1`.

##### 5.3.2 Discover Nodes and Interfaces

```bash
ros2 node list
ros2 topic list -t
ros2 service list -t
ros2 action list -t
```

##### 5.3.3 Inspect Simulation Topic Data

Pick a state or sensor topic from `ros2 topic list -t`, then run:

```bash
TOPIC=/replace/with/actual_topic
ros2 topic type "$TOPIC"
ros2 topic info "$TOPIC" -v
ros2 topic echo "$TOPIC" --once
ros2 topic hz "$TOPIC"
```

`ros2 topic echo --once` exits after one message; `ros2 topic hz` keeps reporting publish rate until you press `Ctrl+C`.

Inspect the message definition for that topic:

```bash
TYPE="$(ros2 topic type "$TOPIC")"
ros2 interface show "$TYPE"
```

##### 5.3.4 Inspect Services and Actions

```bash
# Replace names with the actual values returned by the list commands
ros2 service type /replace/with/actual_service
ros2 service find SERVICE_TYPE

ros2 action info /replace/with/actual_action
```

Confirm the interface type and request fields, then call services or actions using the interface documentation for the delivered version.

##### 5.3.5 Access ROS 2 from the Host or Another Device

Both containers use host networking. External processes need:

- A compatible ROS 2 distribution (Humble recommended)
- The same ROS 2 middleware (default `RMW_IMPLEMENTATION=rmw_cyclonedds_cpp`)
- The same `ROS_DOMAIN_ID` (default `69`)
- `ROS_LOCALHOST_ONLY=1` for local-only communication; for cross-host use, all related processes must use `0`
- The custom interface packages used by the simulation

```bash
source /opt/ros/humble/setup.bash
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
export ROS_DOMAIN_ID=69
export ROS_LOCALHOST_ONLY=1
ros2 node list
```

For cross-host use, set `ROS_LOCALHOST_ONLY` to `0` in `.env`, then run `./stop.sh && ./run.sh`.

If the host is missing the custom interfaces, prefer `./enter.sh motion_control`.

---

## Part 2: Repository Details

### 1. Run Flow

```text
./init.sh: docker pull the configured image and write .env
                 ↓
./run.sh [robot]: start motion_control and mujoco
                 ↓
./stop.sh to stop, or ./clear.sh to clean local artifacts
```

The container `WORKDIR` and `ENGINEAI_ROBOTICS_DIR` are `/apps/engineai_robotics`.

### 2. Runtime Architecture

| Service | Container name | Role | In-container entry |
| --- | --- | --- | --- |
| `motion_control` | `engineai_motion_control` | Run robot motion control | `./run.sh <robot>` |
| `mujoco` | `engineai_mujoco` | Run MuJoCo simulation and visualization | `./run_mujoco.sh <robot>` |

Both services use host networking and host IPC with the existing X11 and device mounts. Motion control listens on TCP port `17667` by default.

### 3. Configuration

On first initialization, `init.sh` creates `.env` from `.env.example`. `.env` is local runtime configuration and should not be committed to Git.

| Variable | Default / example | Purpose |
| --- | --- | --- |
| `IMAGE_REPOSITORY` | `ghcr.io/engineai-robotics/engineai_robotics_sim_runtime` | Image repository |
| `PACKAGE_SUFFIX` | empty or `abc` | Test tag prefix; empty means a release package |
| `LOCAL_IMAGE` | `.../engineai_robotics_sim_runtime:latest` | Image used by Compose |
| `DEFAULT_ROBOT` | `pm01` | Default robot when `./run.sh` is given no argument |
| `RMW_IMPLEMENTATION` | `rmw_cyclonedds_cpp` | ROS 2 middleware for simulation containers |
| `ROS_DOMAIN_ID` | `69` | ROS 2 Domain ID |
| `ROS_LOCALHOST_ONLY` | `1` | `1` limits DDS to the local host |
| `ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT` | `17667` | Virtual Gamepad TCP port |
| `ENGINEAI_MUJOCO_GAMEPAD_PANEL` | `collapsed` | Set `1` to expand the panel at startup or `0` to disable it |

The optional file `docker-compose.override.yml` adds local settings such as host directory mounts without changing `docker-compose.yml`. `run.sh` and `stop.sh` load it automatically when it exists. See [3.2 Start](#32-start).

### 4. Repository Layout

```text
robot_simulation_runtime/
├── LICENSE.txt
├── README.md
├── README_CN.md
├── .env.example
├── .gitignore
├── docker-compose.yml
├── docker-compose.override.yml   # optional, local override, not committed
├── init.sh
├── run.sh
├── enter.sh
├── stop.sh
└── clear.sh
```

### 5. FAQ

#### 5.1 `run.sh` reports a missing `.env` or `LOCAL_IMAGE`

```bash
./init.sh
```

#### 5.2 Do I need to init again after switching robots?

No. The same image already includes all three robots. Run `./run.sh t800` directly.

#### 5.3 The container does not exist or is not running

```bash
docker compose ps
docker compose logs
./run.sh
```

#### 5.4 The MuJoCo window does not appear

```bash
echo "$DISPLAY"
xhost +local:
docker compose logs -f mujoco motion_control
```

#### 5.5 ROS 2 cannot discover nodes or topics

```bash
./enter.sh motion_control
echo "$ROS_DOMAIN_ID"
ros2 node list
```

#### 5.6 `virtual_gamepad` fails to start or pressing `F9` shows no Virtual Gamepad after an update

Your repository revision and local Docker image are out of sync (for example, pulling the new image without `git pull`, or updating the repository without re-running `./init.sh`). Remove any `virtual_gamepad` entries from `docker-compose.override.yml` if present, then sync both in order:

```bash
docker compose down --remove-orphans
git checkout -- docker-compose.yml
git pull
./init.sh
./run.sh
```

## License

This project is licensed under the [BSD 3-Clause License](LICENSE.txt).
