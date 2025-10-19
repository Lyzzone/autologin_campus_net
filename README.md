# autologin_campus_net — 校园网自动登录守护器

这是一个小工具，用于在 Linux 主机上自动检测网络连通性并在校园网要求认证时自动调用登录脚本完成认证。项目将所有运行/日志文件局限于项目目录，便于移植和权限管理。

主要文件
- `auto_campus.py`：守护进程主脚本，周期性检测连通性并在失联时调用登录脚本。
- `auth.py`：实现实际的校园网登录流程（HTTP 请求、可能的 RSA 加密等）。
- `setup_environment.sh`：一键部署脚本，创建虚拟环境、安装依赖、可选安装 systemd 服务并帮助生成 `.env`。
- `systemd/auto_campus.service.template`：systemd 单元模板，安装时会把占位符替换为具体路径/用户/pyenv。
- `.env.template` / `.env`：配置样例与实际运行时的敏感配置（用户名、密码、门户 URL 等）。
- `requirements.txt`：依赖清单（requests, beautifulsoup4, pycryptodome, python-dotenv）。

安全说明
- 默认 `.env` 为敏感信息文件（包含用户名/密码）。请确保 `.env` 的权限为 600，并将其加入 `.gitignore` 以免泄露。

快速开始（推荐）

1) 克隆或把项目拷贝到目标主机。
2) 进入项目目录并运行一键安装脚本：

```bash
cd /path/to/autologin_campus_net
./setup_environment.sh
```

安装脚本会：
- 创建 `venv`（如果不存在）并在其中安装 `requirements.txt`。
- 询问是否使用 pip 镜像源来加速安装。
- 询问是否把服务安装到 systemd 并开机自启（如果选择，会渲染 `systemd/auto_campus.service.template` 并复制到 `/etc/systemd/system/auto_campus.service`，然后 daemon-reload、enable --now）。
- 生成 `.env.template` 并可交互式创建 `.env`（权限 600）。

配置（修改登录用户/密码等）

- 打开并编辑项目内的 `.env`：

```bash
cd /path/to/autologin_campus_net
nano .env
```

示例 `.env`：

```
CAMPUS_USERNAME=1234567890
CAMPUS_PASSWORD=your_password_here
EPORTAL_BASE_URL=http://10.254.241.19/eportal/
SERVICE_NAME=电信
```

修改后若使用 systemd，请重启服务：

```bash
sudo systemctl restart auto_campus.service
sudo journalctl -u auto_campus.service -n 200 --no-pager
```

或如果你直接以脚本运行：

```bash
./venv/bin/python auto_campus.py
```

临时测试（不改 `.env`）：

```bash
CAMPUS_USERNAME=2020123456 CAMPUS_PASSWORD='临时密码' ./venv/bin/python auto_campus.py
```

systemd 安装细节

- 模板文件位于：`systemd/auto_campus.service.template`，安装脚本会替换：
	- `__USER__` -> 运行服务的系统用户（通常是当前用户）
	- `__BASE_DIR__` -> 项目绝对路径
	- `__PYTHON_BIN__` -> venv 中的 Python 可执行路径

- 手动安装（如果你不想使用安装脚本）：

```bash
sudo cp systemd/auto_campus.service /etc/systemd/system/auto_campus.service
sudo systemctl daemon-reload
sudo systemctl enable --now auto_campus.service
```

日志与排错

- 主日志（脚本写入）：`campus_net.log`（位于项目目录）。
- systemd 日志可用 journalctl 查看：

```bash
sudo journalctl -u auto_campus.service -f
tail -f campus_net.log
```

常见问题
- 报错 `ModuleNotFoundError: No module named 'dotenv'`：说明服务在系统 python 下运行或 venv 未激活。解决方法：确保 service 使用 venv 的 Python（安装脚本会处理），或者在主机上安装 python-dotenv。
- 报错 `未找到 PyCryptodome`：登录需要 RSA 加密时会失败。解决：在 venv 中安装 `pycryptodome`（`pip install pycryptodome`）。
- 如果服务未启用或失败，先运行：

```bash
sudo systemctl status auto_campus.service
sudo journalctl -xe
```

安全建议
- 将 `.env` 加入 `.gitignore`：

```bash
echo ".env" >> .gitignore
```

- 为 `.env` 设置最小权限：

```bash
chmod 600 .env
```

开发与贡献
- 欢迎改进 `auth.py` 以支持更多门户类型或更可靠的连通性检测。
- 若添加新依赖，请更新 `requirements.txt`。
