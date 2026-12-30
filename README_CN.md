# EngineAI Robotics 仿真运行环境

[English](./README.md) | 简体中文

本仓库通过 Docker Compose 启动运动控制和带内嵌虚拟手柄的 MuJoCo 仿真。应用以成品镜像分发，一份镜像包含 `pm01`、`t800`、`t800pro`。换机型只需 `./run.sh [robot]`，不必重新 init。

---

## 第一部分：快速启动与教程

### 1. 环境准备

#### 1.1 宿主机要求

开始前请准备：

- Linux x86_64 宿主机，推荐 Ubuntu 22.04
- Docker Engine
- Docker Compose v2（`docker compose`）或 v1（`docker-compose`）
- Linux 图形桌面和有效的 `DISPLAY`，用于显示 MuJoCo 窗口
- 足够的磁盘空间用于本地 Docker 镜像

本文统一使用 Compose v2 命令。若只安装了 Compose v1，请将示例中的 `docker compose` 替换为 `docker-compose`；仓库脚本会自动识别两种版本。

#### 1.2 安装依赖

请先按照 Docker 官方文档安装 Docker Engine 和 Docker Compose。Debian/Ubuntu 用户还需要：

```bash
sudo apt-get update
sudo apt-get install -y curl python3 x11-xserver-utils ca-certificates
```

确认 Docker 和图形环境可用：

```bash
docker version
docker compose version
echo "$DISPLAY"
```

当前用户应能直接运行 Docker。若 `docker version` 提示权限不足，请按照 Docker 安装文档配置非 root 用户权限，然后重新登录。

### 2. 快速开始

#### 2.1 初始化并启动

> [!IMPORTANT]
> **代码与镜像版本需配套使用**：当前版本已将虚拟手柄内嵌至 MuJoCo（移除原独立 `virtual_gamepad` 容器）。**已克隆旧版仓库的用户，请务必先执行 `git pull` 更新本仓库代码与脚本，再运行 `./init.sh` 拉取最新镜像**（完整步骤见 [2.4 更新代码与镜像](#24-更新代码与镜像)），切勿混用新旧代码与镜像。

```bash
./init.sh          # 从默认 GHCR 镜像源拉取 :latest（含三机）
# 国内网络也可从阿里云 ACR 拉取：
./init.sh --repository acr-engineai-robotics-open-registry.cn-wulanchabu.cr.aliyuncs.com/engineai-robotics-open/engineai_robotics_sim_runtime
./run.sh           # 默认机型 pm01
./run.sh t800      # 同一镜像切换机型，不必重新 init
```

确认两个服务均为运行状态：

```bash
docker compose ps
```

MuJoCo 窗口中会显示虚拟手柄面板。

##### 可选：启用 NVIDIA GPU

`./init.sh` 会询问是否为 MuJoCo 启用 GPU。若选择 `y`，宿主机必须先安装 NVIDIA 驱动和 NVIDIA Container Toolkit：

```bash
nvidia-smi
```

安装 NVIDIA Container Toolkit 后，将 NVIDIA Runtime 配置到 Docker 并重启 Docker：

```bash
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker
```

然后在 `docker-compose.yml` 中需要使用 GPU 的服务下添加 `gpus: all`。例如为 MuJoCo 启用 GPU：

```yaml
services:
  mujoco:
    gpus: all
    environment:
      - NVIDIA_VISIBLE_DEVICES=all
      - NVIDIA_DRIVER_CAPABILITIES=all
```

如运动控制程序也需要 GPU，请在 `motion_control` 服务中添加相同配置。修改后重新启动：

```bash
./stop.sh
./run.sh
./enter.sh mujoco 后跑 nvidia-smi，确认容器内能看到 GPU
```

`NVIDIA_DRIVER_CAPABILITIES=all` 只声明允许挂载的驱动能力，不能单独启用 GPU；还需要 Container Toolkit 和 `gpus: all`。`gpus` 配置需要 Docker Compose 2.30.0 或更高版本，可用 `docker compose version` 检查。旧版 Compose 可升级 Compose，或将服务中的 `gpus: all` 替换为 `runtime: nvidia`，并保留上述两个环境变量。

MuJoCo 窗口中会显示虚拟手柄面板。第一次构建和第一次启动所需时间取决于网络、镜像缓存和宿主机性能。

#### 2.2 操作机器人

在 MuJoCo 窗口中按 **F9** 展开虚拟手柄。

1. 在 IP 和端口输入框中填写要控制的仿真目标。本机默认使用 `127.0.0.1` 和 `17667`。
2. 点击 **Connect**，连接后勾选 **Enable** 开始通过 TCP 发送控制数据。
3. 使用界面按键操作机器人，同时在 MuJoCo 窗口中观察运动。

需要切换控制对象时，先取消勾选 **Enable**，再填写目标主机的 IP 地址和该实例监听的 TCP 端口，点击 **Reconnect** 后重新勾选 **Enable**。

#### 2.3 查看日志和停止仿真

```bash
# 查看全部服务日志，按 Ctrl+C 退出日志跟踪
docker compose logs -f

# 停止并删除本次运行的容器
./stop.sh
```

`stop.sh` 不会删除本地镜像或 `.env`。同一镜像再次启动：

```bash
./run.sh
```

#### 2.4 更新代码与镜像

本仓库的 Compose 配置、启动脚本与容器镜像版本强绑定。本地已有旧版本时，请按以下顺序更新：

```bash
# 1. 先停止正在运行的旧容器
./stop.sh

# 2. 若之前执行 init.sh 时启用过 GPU，先还原对 docker-compose.yml 的本地修改以免 git pull 冲突
git checkout -- docker-compose.yml

# 3. 先拉取最新仓库代码，再拉取最新镜像并更新 .env（按提示重新选择是否启用 GPU）
git pull
./init.sh

# 4. 启动新版服务
./run.sh
```

注意：
- 若本地创建过 `docker-compose.override.yml`，更新后请删除其中对 `virtual_gamepad` 服务的引用，再执行 `./stop.sh` 或 `./run.sh`。
- 若已先执行 `git pull` 导致旧 `engineai_virtual_gamepad` 容器残留，运行 `./stop.sh`（或 `docker compose down --remove-orphans`）即可自动清理。
- `init.sh` 会自动沿用 `.env` 中已保存的镜像源（如阿里云 ACR）；如需切换镜像源可传入 `--repository`（详见 [3.1 初始化](#31-初始化)）。

### 3. 脚本功能与用法

| 脚本 | 功能 | 常用命令 |
| --- | --- | --- |
| `init.sh` | `docker pull` 约定镜像并更新 `.env` | `./init.sh` |
| `run.sh` | 启动两个仿真服务 | `./run.sh [robot]` |
| `enter.sh` | 进入运行中的容器，并加载 ROS 2 | `./enter.sh motion_control` |
| `stop.sh` | 停止并删除两个仿真服务容器 | `./stop.sh` |
| `clear.sh` | 停止容器并清理本地镜像 | `./clear.sh` |

#### 3.1 初始化

```bash
./init.sh                                      # :latest（默认 GHCR）
./init.sh --repository acr-engineai-robotics-open-registry.cn-wulanchabu.cr.aliyuncs.com/engineai-robotics-open/engineai_robotics_sim_runtime  # 从阿里云 ACR 拉取
./init.sh --repository registry.example.com/org/image # 从指定镜像源拉取
./init.sh --suffix abc                         # :abc-latest（测试包，不拉 latest）
```

默认镜像源：

```text
ghcr.io/engineai-robotics/engineai_robotics_sim_runtime
```

国内可用阿里云 ACR：

```text
acr-engineai-robotics-open-registry.cn-wulanchabu.cr.aliyuncs.com/engineai-robotics-open/engineai_robotics_sim_runtime
```

| 场景 | 命令 | 拉取的 tag |
|------|------|------------|
| 正式包 | `./init.sh` | `latest` |
| 测试包 | `./init.sh --suffix abc` | `abc-latest` |

换机型不必重新 init。

使用本地镜像时，若没有 `.env`，先从 `.env.example` 复制一份。把 `LOCAL_IMAGE=engineai_robotics_sim_runtime:mjui-local` 中的值换成实际本地标签，再直接运行 `./run.sh`。

从旧版本升级时，请先 `git pull` 更新本仓库代码，再执行 `./init.sh` 拉取最新镜像，完整步骤见 [2.4 更新代码与镜像](#24-更新代码与镜像)。如需回滚旧版本，请将本仓库代码、镜像和本地配置一起恢复到对应旧版本。

#### 3.2 启动

```bash
./run.sh           # DEFAULT_ROBOT，默认 pm01
./run.sh pm01
./run.sh t800
./run.sh t800pro
```

同时启动：

- `motion_control`：机器人运动控制
- `mujoco`：MuJoCo 仿真和可视化

机型优先级：`./run.sh` 参数 > `.env` 的 `DEFAULT_ROBOT` > `pm01`。

可选：映射宿主机目录。在仓库根目录创建 `docker-compose.override.yml` 后，`./run.sh` 和 `./stop.sh` 会自动将其与 `docker-compose.yml` 合并。Compose 会把 override 中的 `volumes` 追加到默认挂载上，无需改仓库里的 Compose 文件。

```yaml
# docker-compose.override.yml 示例
services:
  motion_control:
    volumes:
      - ./data:/data
  mujoco:
    volumes:
      - ./data:/data
```

该文件是本地配置，不要提交到 Git。需要多个服务看到同一目录时，请在对应服务下分别添加相同的 volume。

#### 3.3 进入容器

容器启动后可打开另一个终端执行：

```bash
./enter.sh                    # 默认进入 motion_control
./enter.sh motion_control
./enter.sh mujoco
```

`enter.sh` 使用当前宿主机用户的 UID/GID 进入容器，工作目录为 `/apps/engineai_robotics`，并加载 ROS 2 Humble。

#### 3.4 停止和清理

正常结束仿真使用：

```bash
./stop.sh
./clear.sh                    # 停止容器并删除本仓库用过的镜像
./clear.sh --images
./clear.sh -y
```

`clear.sh` 不删除 `.env`。

### 4. Virtual Gamepad 教程

用 `./run.sh` 启动两个服务。在 MuJoCo 窗口中按 **F9**，点击 **Connect**，连接后勾选 **Enable**。本机地址使用 `127.0.0.1`。如需改端口，在 `.env` 设置 `ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT`，两个服务会使用相同端口。

同时按住 **Q+E**、**Q+J**、**Q+K**，分别请求 `passive`、`pd_stand`、`rl_basic`。掉线后点击 **Reconnect**，再重新启用手柄。如果面板显示 **Busy**，请关闭已连接的其他 TCP 手柄程序。取消 **Enable** 或收起面板时会释放输入，TCP 连接仍保持。

排查连接时可运行 `docker compose logs -f mujoco motion_control`。

### 5. 二次开发

本仓库提供仿真运行环境。二次开发可参考下面两个仓库。

#### 5.1 ROS 2 用例

[engineai_ros2_workspace](https://github.com/engineai-robotics/engineai_ros2_workspace) 是 EngineAI 机器人的 ROS 2 工作空间，包含 ROS 2 接口和示例代码，用于基于 ROS 2 的接口调用与二次开发。

#### 5.2 SDK

[EngineAI Robotics SDK](https://github.com/engineai-robotics/engineai_robotics_sdk) 提供C++和Python的二次开发接口，并包含相关实例，可在本仿真环境上验证并进一步开发。

#### 5.3 ROS 2 教程

仿真环境使用 ROS 2 Humble，仿真容器默认使用 **Cyclone DDS**（`rmw_cyclonedds_cpp`）。ROS 默认设置为 `ROS_DOMAIN_ID=69` 和 `ROS_LOCALHOST_ONLY=1`。前者用于隔离不同 ROS 2 Domain，后者将 DDS 通信限制在本机。推荐先在 `motion_control` 容器内学习和调试，因为容器内已经安装当前仿真包所需的自定义接口。

##### 5.3.1 进入 ROS 2 环境

先运行仿真，再打开一个新终端：

```bash
./enter.sh motion_control

# 确认环境已经加载
echo "$ROS_DISTRO"
echo "$ROS_DOMAIN_ID"
echo "$ROS_LOCALHOST_ONLY"
```

正常情况下分别输出 `humble`、`69` 和 `1`。

##### 5.3.2 发现节点和接口

```bash
ros2 node list
ros2 topic list -t
ros2 service list -t
ros2 action list -t
```

##### 5.3.3 查看仿真话题数据

先从 `ros2 topic list -t` 中选择一个状态或传感器话题，然后执行：

```bash
TOPIC=/replace/with/actual_topic
ros2 topic type "$TOPIC"
ros2 topic info "$TOPIC" -v
ros2 topic echo "$TOPIC" --once
ros2 topic hz "$TOPIC"
```

`ros2 topic echo --once` 接收一条消息后退出；`ros2 topic hz` 会持续统计发布频率，按 `Ctrl+C` 退出。

查看该话题的消息结构：

```bash
TYPE="$(ros2 topic type "$TOPIC")"
ros2 interface show "$TYPE"
```

##### 5.3.4 查看服务和动作

```bash
# 将名称替换为 list 命令返回的实际值
ros2 service type /replace/with/actual_service
ros2 service find SERVICE_TYPE

ros2 action info /replace/with/actual_action
```

确认接口类型和请求字段后，再根据交付版本的接口文档调用服务或动作。

##### 5.3.5 从宿主机或其他设备访问 ROS 2

两个容器使用 host network。外部进程需要：

- 兼容的 ROS 2 发行版（推荐 Humble）
- 相同的 ROS 2 中间件（默认 `RMW_IMPLEMENTATION=rmw_cyclonedds_cpp`）
- 相同的 `ROS_DOMAIN_ID`（默认 `69`）
- 本机通信可用 `ROS_LOCALHOST_ONLY=1`；跨主机时所有相关进程都必须为 `0`
- 已加载仿真使用的自定义接口包

```bash
source /opt/ros/humble/setup.bash
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
export ROS_DOMAIN_ID=69
export ROS_LOCALHOST_ONLY=1
ros2 node list
```

跨主机时把 `.env` 中的 `ROS_LOCALHOST_ONLY` 改为 `0`，然后 `./stop.sh && ./run.sh`。

如果宿主机缺少自定义接口，优先使用 `./enter.sh motion_control`。

---

## 第二部分：仓库详细说明

### 1. 运行流程

```text
./init.sh：docker pull 约定镜像，写入 .env
                 ↓
./run.sh [robot]：启动 motion_control 和 mujoco
                 ↓
./stop.sh 停止，或 ./clear.sh 清理本地产物
```

容器 `WORKDIR` 与 `ENGINEAI_ROBOTICS_DIR` 为 `/apps/engineai_robotics`。

### 2. 运行架构

| 服务 | 容器名 | 职责 | 容器内入口 |
| --- | --- | --- | --- |
| `motion_control` | `engineai_motion_control` | 运行机器人运动控制 | `./run.sh <robot>` |
| `mujoco` | `engineai_mujoco` | 运行 MuJoCo 仿真和可视化 | `./run_mujoco.sh <robot>` |

两个服务使用 host network 和 host IPC，并挂载宿主机的 X11 和设备。运动控制默认监听 TCP 端口 `17667`。

### 3. 配置说明

首次初始化时，`init.sh` 从 `.env.example` 创建 `.env`。`.env` 是本地运行配置，不应提交到 Git。

| 变量 | 默认值/示例 | 作用 |
| --- | --- | --- |
| `IMAGE_REPOSITORY` | `ghcr.io/engineai-robotics/engineai_robotics_sim_runtime` | 镜像仓库 |
| `PACKAGE_SUFFIX` | 空 或 `abc` | 测试 tag 前缀；为空表示正式包 |
| `LOCAL_IMAGE` | `.../engineai_robotics_sim_runtime:latest` | Compose 使用的镜像 |
| `DEFAULT_ROBOT` | `pm01` | `./run.sh` 未传机型时的默认值 |
| `RMW_IMPLEMENTATION` | `rmw_cyclonedds_cpp` | 仿真容器的 ROS 2 中间件 |
| `ROS_DOMAIN_ID` | `69` | ROS 2 Domain ID |
| `ROS_LOCALHOST_ONLY` | `1` | `1` 表示 DDS 仅限本机 |
| `ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT` | `17667` | Virtual Gamepad TCP 端口 |
| `ENGINEAI_MUJOCO_GAMEPAD_PANEL` | `collapsed` | `1` 启动时展开面板，`0` 禁用面板 |

可选文件 `docker-compose.override.yml` 用于在不修改 `docker-compose.yml` 的前提下增加宿主机目录映射等本地配置。文件存在时由 `run.sh` / `stop.sh` 自动加载。详见 [3.2 启动](#32-启动)。

### 4. 仓库文件说明

```text
robot_simulation_runtime/
├── LICENSE.txt
├── README.md
├── README_CN.md
├── .env.example
├── .gitignore
├── docker-compose.yml
├── docker-compose.override.yml   # 可选，本地覆盖，不提交
├── init.sh
├── run.sh
├── enter.sh
├── stop.sh
└── clear.sh
```

### 5. 常见问题

#### 5.1 `run.sh` 提示缺少 `.env` 或 `LOCAL_IMAGE`

```bash
./init.sh
```

#### 5.2 换机型是否需要重新 init

不需要。同一镜像已包含三机，直接 `./run.sh t800`。

#### 5.3 容器不存在或没有运行

```bash
docker compose ps
docker compose logs
./run.sh
```

#### 5.4 MuJoCo 窗口没有出现

```bash
echo "$DISPLAY"
xhost +local:
docker compose logs -f mujoco motion_control
```

#### 5.5 ROS 2 无法发现节点或话题

```bash
./enter.sh motion_control
echo "$ROS_DOMAIN_ID"
ros2 node list
```

#### 5.6 更新后 `virtual_gamepad` 启动报错，或按 `F9` 无虚拟手柄面板

仓库代码与本地镜像版本不匹配（例如只拉取了新镜像未 `git pull` 更新仓库代码，或只更新了代码未重新执行 `./init.sh`）。若本地有 `docker-compose.override.yml`，请先删除其中的 `virtual_gamepad` 配置，然后按顺序同步代码与镜像：

```bash
docker compose down --remove-orphans
git checkout -- docker-compose.yml
git pull
./init.sh
./run.sh
```

## 许可证

本项目基于 [BSD 3-Clause 许可证](LICENSE.txt) 开源。
