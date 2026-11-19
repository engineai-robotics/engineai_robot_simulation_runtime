# EngineAI Robotics 仿真运行环境

[English](./README.md) | 简体中文

本仓库通过 Docker Compose 启动运动控制、MuJoCo 仿真和 Virtual Gamepad。应用以成品镜像分发，一份镜像包含 `pm01`、`t800`、`t800pro`。换机型只需 `./run.sh [robot]`，不必重新 init。

---

## 第一部分：快速启动与教程

### 1. 环境准备

#### 1.1 宿主机要求

开始前请准备：

- Linux x86_64 宿主机，推荐 Ubuntu 22.04
- Docker Engine
- Docker Compose v2（`docker compose`）或 v1（`docker-compose`）
- Linux 图形桌面和有效的 `DISPLAY`，用于显示 MuJoCo 和 Virtual Gamepad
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

```bash
./init.sh          # 从默认 GHCR 镜像源拉取 :latest（含三机）
# 国内网络也可从阿里云 ACR 拉取：
./init.sh --repository acr-engineai-robotics-open-registry.cn-wulanchabu.cr.aliyuncs.com/engineai-robotics-open/engineai_robotics_sim_runtime
./run.sh           # 默认机型 pm01
./run.sh t800      # 同一镜像切换机型，不必重新 init
```

确认三个服务均为运行状态：

```bash
docker compose ps
```

正常情况下桌面会出现 MuJoCo 和 Virtual Gamepad 窗口。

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

如运动控制程序也需要 GPU，请在 `motion_control` 服务中添加相同配置；Virtual Gamepad 通常不需要 GPU。修改后重新启动：

```bash
./stop.sh
./run.sh
./enter.sh mujoco 后跑 nvidia-smi，确认容器内能看到 GPU
```

`NVIDIA_DRIVER_CAPABILITIES=all` 只声明允许挂载的驱动能力，不能单独启用 GPU；还需要 Container Toolkit 和 `gpus: all`。`gpus` 配置需要 Docker Compose 2.30.0 或更高版本，可用 `docker compose version` 检查。旧版 Compose 可升级 Compose，或将服务中的 `gpus: all` 替换为 `runtime: nvidia`，并保留上述两个环境变量。

正常情况下，桌面会出现 MuJoCo 和 Virtual Gamepad 窗口。第一次构建和第一次启动所需时间取决于网络、镜像缓存和宿主机性能。

#### 2.2 操作机器人

在 Virtual Gamepad 中：

1. 在 IP 和端口输入框中填写要控制的仿真目标。本机默认使用 `127.0.0.1` 和 `17667`。
2. 勾选 **Enable** 开始通过 TCP 发送控制数据。
3. 使用界面按键操作机器人，同时在 MuJoCo 窗口中观察运动。

需要切换控制对象时，先取消勾选 **Enable**，再填写目标主机的 IP 地址和该实例监听的 TCP 端口，最后重新勾选 **Enable**。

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

### 3. 脚本功能与用法

| 脚本 | 功能 | 常用命令 |
| --- | --- | --- |
| `init.sh` | `docker pull` 约定镜像并更新 `.env` | `./init.sh` |
| `run.sh` | 启动三个仿真服务 | `./run.sh [robot]` |
| `enter.sh` | 进入运行中的容器，并加载 ROS 2 | `./enter.sh motion_control` |
| `stop.sh` | 停止并删除三个仿真服务容器 | `./stop.sh` |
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
- `virtual_gamepad`：虚拟手柄界面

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
./enter.sh virtual_gamepad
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

`./run.sh` 会自动启动 Virtual Gamepad，无需单独运行容器。

1. 确认服务已启动：

   ```bash
   docker compose ps virtual_gamepad
   ```

2. 在界面中填写目标 IP 和端口：

   - 控制同一宿主机上由本仓库启动的仿真实例时，使用 `127.0.0.1:17667`。
   - 控制其他主机或其他端口上的实例时，填写目标主机可达的 IP 地址和对应的 TCP 监听端口。端口默认使用 17667。
   - 切换控制对象时，先取消勾选 **Enable**，修改 IP 和端口后再重新启用。

3. 勾选 **Enable**，再开始操作。未启用时界面不会发送控制数据。
4. 出现异常时，确认目标端口可达且未被防火墙拦截，然后查看日志或进入容器：

   ```bash
   docker compose logs -f virtual_gamepad
   ./enter.sh virtual_gamepad
   ```

### 5. 二次开发

本仓库提供仿真运行环境。二次开发可参考下面两个仓库。

#### 5.1 ROS 2 用例

[engineai_ros2_workspace](https://github.com/engineai-robotics/engineai_ros2_workspace) 是 EngineAI 机器人的 ROS 2 工作空间，包含 ROS 2 接口和示例代码，用于基于 ROS 2 的接口调用与二次开发。

#### 5.2 SDK

[EngineAI Robotics SDK](https://github.com/engineai-robotics/engineai_robotics_sdk) 提供C++和Python的二次开发接口，并包含相关实例，可在本仿真环境上验证并进一步开发。

#### 5.3 ROS 2 教程

仿真环境使用 ROS 2 Humble，默认 `ROS_DOMAIN_ID=69`、`ROS_LOCALHOST_ONLY=1`。前者用于隔离不同 ROS 2 Domain，后者将 DDS 通信限制在本机。推荐先在 `motion_control` 容器内学习和调试，因为容器内已经安装当前仿真包所需的自定义接口。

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

三个容器使用 host network。外部进程需要：

- 兼容的 ROS 2 发行版（推荐 Humble）
- 相同的 `ROS_DOMAIN_ID`（默认 `69`）
- 本机通信可用 `ROS_LOCALHOST_ONLY=1`；跨主机时所有相关进程都必须为 `0`
- 已加载仿真使用的自定义接口包

```bash
source /opt/ros/humble/setup.bash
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
./run.sh [robot]：启动 motion_control、mujoco、virtual_gamepad
                 ↓
./stop.sh 停止，或 ./clear.sh 清理本地产物
```

容器 `WORKDIR` 与 `ENGINEAI_ROBOTICS_DIR` 为 `/apps/engineai_robotics`。

### 2. 运行架构

| 服务 | 容器名 | 职责 | 容器内入口 |
| --- | --- | --- | --- |
| `motion_control` | `engineai_motion_control` | 运行机器人运动控制 | `./run.sh <robot>` |
| `mujoco` | `engineai_mujoco` | 运行 MuJoCo 仿真和可视化 | `./run_mujoco.sh <robot>` |
| `virtual_gamepad` | `engineai_virtual_gamepad` | 运行虚拟手柄界面 | `./run_virtual_gamepad.sh` |

三个服务使用 host network 和 host IPC，共享宿主机的 X11、`/tmp`、`/dev` 和 `/dev/shm`。运动控制默认监听 TCP 端口 `17667`。

### 3. 配置说明

首次初始化时，`init.sh` 从 `.env.example` 创建 `.env`。`.env` 是本地运行配置，不应提交到 Git。

| 变量 | 默认值/示例 | 作用 |
| --- | --- | --- |
| `IMAGE_REPOSITORY` | `ghcr.io/engineai-robotics/engineai_robotics_sim_runtime` | 镜像仓库 |
| `PACKAGE_SUFFIX` | 空 或 `abc` | 测试 tag 前缀；为空表示正式包 |
| `LOCAL_IMAGE` | `.../engineai_robotics_sim_runtime:latest` | Compose 使用的镜像 |
| `DEFAULT_ROBOT` | `pm01` | `./run.sh` 未传机型时的默认值 |
| `ROS_DOMAIN_ID` | `69` | ROS 2 Domain ID |
| `ROS_LOCALHOST_ONLY` | `1` | `1` 表示 DDS 仅限本机 |
| `ENGINEAI_VIRTUAL_GAMEPAD_TCP_PORT` | `17667` | Virtual Gamepad TCP 端口 |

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

#### 5.4 MuJoCo 或 Virtual Gamepad 窗口没有出现

```bash
echo "$DISPLAY"
xhost +local:
docker compose logs -f mujoco virtual_gamepad
```

#### 5.5 ROS 2 无法发现节点或话题

```bash
./enter.sh motion_control
echo "$ROS_DOMAIN_ID"
ros2 node list
```

## 许可证

本项目基于 [BSD 3-Clause 许可证](LICENSE.txt) 开源。
