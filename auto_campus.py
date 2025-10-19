import os
import time
import subprocess
import sys
from datetime import datetime
from pathlib import Path

# 项目根目录（基于本脚本的位置），这样可以使用相对路径部署到任意目录
BASE_DIR = Path(__file__).resolve().parent
# 日志文件路径（仓库内）
LOGFILE = str(BASE_DIR / "campus_net.log")
# 校园网登录脚本路径（相对项目根）
LOGIN_SCRIPT = str(BASE_DIR / "auth.py")
# 检测间隔（秒）
CHECK_INTERVAL = 60
# 用来检测的外部 域名/主机
PING_TARGET = "baidu.com"

def is_connected():
    """检测网络是否可用"""
    try:
        subprocess.check_output(
            ["ping", "-c", "2", "-W", "3", PING_TARGET],
            stderr=subprocess.DEVNULL
        )
        return True
    except subprocess.CalledProcessError:
        return False

def log(message):
    """写日志"""
    with open(LOGFILE, "a") as f:
        f.write(f"{datetime.now():%Y-%m-%d %H:%M:%S} {message}\n")

def relogin():
    """调用校园网登录脚本"""
    try:
        result = subprocess.run(
            [sys.executable, LOGIN_SCRIPT],
            capture_output=True,
            text=True
        )
        if result.returncode == 0:
            log("重连成功 ✅")
        else:
            log(f"重连失败 ❌: {result.stderr.strip()}")
    except Exception as e:
        log(f"执行登录脚本异常 ❌: {e}")

def main():
    log("校园网自动登录程序启动")
    while True:
        if not is_connected():
            log("检测到网络断开")
            relogin()
        time.sleep(CHECK_INTERVAL)

if __name__ == "__main__":
    main()
