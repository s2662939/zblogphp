#!/bin/sh
# TS12 entrypoint — 容器启动时为挂载目录补齐权限。
# 目的：Apache worker 以 www-data(uid 33) 运行；NAS 挂载文件属主通常不是 33，
#       若权限不足会报 Permission denied。此处只调整权限位，不改属主，
#       兼容群晖/飞牛网络文件系统，也避免影响宿主机文件归属。
set -eu

if [ -d /var/www/html ]; then
    # 目录加 x（可进入），文件加 r（可读）
    chmod -R a+rX /var/www/html 2>/dev/null || true
fi

# zb_users 需可写：安装向导写 c_option.php、Z-Blog 缓存/日志。
# zb_users/upload 若为独立挂载点，同样被此语句覆盖到。
if [ -d /var/www/html/zb_users ]; then
    chmod -R a+rwX /var/www/html/zb_users 2>/dev/null || true
fi

# php 官方镜像的 docker-php-entrypoint 会处理 apache2-foreground。
# 无参数时兜底启动 Apache，避免 compose 未传 CMD 导致容器空转退出。
if [ "$#" -eq 0 ]; then
    set -- apache2-foreground
fi
exec docker-php-entrypoint "$@"
