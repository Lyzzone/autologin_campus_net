#!/usr/bin/env bash
set -euo pipefail

# 一键部署脚本：在项目目录内创建 venv、安装依赖、创建日志文件，
# 并可选择将 systemd 服务安装到系统。

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="$PROJECT_DIR/venv"
PYTHON_BIN="$VENV_DIR/bin/python"
SERVICE_TEMPLATE="$PROJECT_DIR/systemd/auto_campus.service.template"

echo "项目目录: $PROJECT_DIR"

if [ ! -d "$VENV_DIR" ]; then
  echo "创建虚拟环境: $VENV_DIR"
  python3 -m venv "$VENV_DIR"
else
  echo "虚拟环境已存在: $VENV_DIR"
fi

# 安装依赖（不自动升级 pip）
echo "安装依赖..."
read -p "是否使用 pip 镜像源以加速安装？ [y/N]: " use_mirror
use_mirror=${use_mirror:-N}
PIP_INDEX_OPTION=""
if [[ "$use_mirror" =~ ^[Yy]$ ]]; then
  echo "请选择镜像源："
  echo "  1) 清华 https://pypi.tuna.tsinghua.edu.cn/simple"
  echo "  2) 阿里 https://mirrors.aliyun.com/pypi/simple/"
  echo "  3) 豆瓣 https://pypi.doubanio.com/simple/"
  echo "  4) 自定义"
  read -p "请输入选项编号 (默认 1): " mirror_choice
  mirror_choice=${mirror_choice:-1}
  case "$mirror_choice" in
    1)
      MIRROR_URL="https://pypi.tuna.tsinghua.edu.cn/simple" ;;
    2)
      MIRROR_URL="https://mirrors.aliyun.com/pypi/simple/" ;;
    3)
      MIRROR_URL="https://pypi.doubanio.com/simple/" ;;
    4)
      read -p "请输入自定义镜像 URL (例如 https://example.com/simple): " MIRROR_URL ;;
    *)
      MIRROR_URL="https://pypi.tuna.tsinghua.edu.cn/simple" ;;
  esac
  PIP_INDEX_OPTION="-i $MIRROR_URL"
  echo "将使用镜像： $MIRROR_URL"
fi

# 使用选择的镜像/索引安装 requirements
"$PYTHON_BIN" -m pip install $PIP_INDEX_OPTION -r "$PROJECT_DIR/requirements.txt"
# 需要 dotenv 支持
"$PYTHON_BIN" -m pip install $PIP_INDEX_OPTION python-dotenv

# 创建日志文件并设定权限
LOGFILE="$PROJECT_DIR/campus_net.log"
if [ ! -f "$LOGFILE" ]; then
  touch "$LOGFILE"
  echo "`date +'%Y-%m-%d %H:%M:%S'` 项目日志文件创建" > "$LOGFILE"
  echo "已创建日志: $LOGFILE"
fi

chmod 644 "$LOGFILE"

echo
read -p "是否要把服务安装到 systemd 并开机自启动？ [y/N]: " install_service
install_service=${install_service:-N}
if [[ "$install_service" =~ ^[Yy]$ ]]; then
  # 需要 sudo 权限来写入 /etc/systemd/system
  if [ ! -f "$SERVICE_TEMPLATE" ]; then
    echo "找不到 systemd 模板文件: $SERVICE_TEMPLATE"
    exit 1
  fi

  TARGET_SERVICE="/etc/systemd/system/auto_campus.service"
  # 询问运行用户（默认当前用户）
  read -p "以哪个系统用户运行服务？(默认: $USER): " svc_user
  svc_user=${svc_user:-$USER}

  # 使用虚拟环境的 Python 可执行文件
  python_bin="$PYTHON_BIN"

  echo "生成 systemd 单元并安装到 $TARGET_SERVICE"
  sudo sh -c "sed '
    s#__USER__#${svc_user}#g; 
    s#__BASE_DIR__#${PROJECT_DIR}#g; 
    s#__PYTHON_BIN__#${python_bin}#g' \"$SERVICE_TEMPLATE\" > $TARGET_SERVICE"

  sudo systemctl daemon-reload
  sudo systemctl enable --now auto_campus.service
  echo "已安装并启用 auto_campus.service"
  sudo systemctl status auto_campus.service --no-pager || true
else
  echo "跳过安装 systemd 单元。你可以以后运行 setup_environment.sh 再次选择安装。"
fi

echo "部署完成。你可以使用以下命令查看日志或服务状态："
echo "  tail -f $PROJECT_DIR/campus_net.log"
echo "  sudo systemctl status auto_campus.service"

# 生成 .env.template（如果不存在）并引导用户创建 .env
ENV_TEMPLATE="$PROJECT_DIR/.env.template"
ENV_FILE="$PROJECT_DIR/.env"
if [ ! -f "$ENV_TEMPLATE" ]; then
  cat > "$ENV_TEMPLATE" <<'EOF'
# CAMPUS 系统配置示例
CAMPUS_USERNAME=2020021092
CAMPUS_PASSWORD=lsw0987654...
EPORTAL_BASE_URL=http://10.254.241.19/eportal/
SERVICE_NAME=电信
EOF
  echo "已创建示例环境模板: $ENV_TEMPLATE"
fi

if [ ! -f "$ENV_FILE" ]; then
  echo
  read -p "是否现在交互式创建 .env（会包含敏感信息，文件权限设为 600）？ [y/N]: " create_env
  create_env=${create_env:-N}
  if [[ "$create_env" =~ ^[Yy]$ ]]; then
    read -p "CAMPUS_USERNAME: " in_user
    read -s -p "CAMPUS_PASSWORD: " in_pass
    echo
    read -p "EPORTAL_BASE_URL (默认 http://10.254.241.19/eportal/): " in_url
    in_url=${in_url:-http://10.254.241.19/eportal/}
    read -p "SERVICE_NAME (默认 电信): " in_service
    in_service=${in_service:-电信}

    cat > "$ENV_FILE" <<EOF
CAMPUS_USERNAME=${in_user}
CAMPUS_PASSWORD=${in_pass}
EPORTAL_BASE_URL=${in_url}
SERVICE_NAME=${in_service}
EOF

    chmod 600 "$ENV_FILE"
    echo "已创建 $ENV_FILE（权限 600）"
  else
    echo "跳过创建 .env。你可以手动从 .env.template 创建 .env。"
  fi
fi
