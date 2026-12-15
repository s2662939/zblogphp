#!/bin/sh
# TS12 entrypoint — 容器启动时为挂载目录补齐权限。
# 目的：Apache worker 以 www-data(uid 33) 运行；NAS 挂载文件属主通常不是 33，
#       若权限不足会报 Permission denied。此处只调整权限位，不改属主，
#       兼容群晖/飞牛网络文件系统，也避免影响宿主机文件归属。
set -eu

if [ -d /var/www/html ]; then
    # 目录加 x（可进入），文件加 r（可读）
    chmod -R a+rX /var/www/html 2>/dev/null || true
    # 站点根目录需可写：Z-Blog 静态管理中心(STACentre)把 .htaccess 写到站点根，
    # 根目录不可写时插件的「生成/删除 .htaccess」会静默失败。
    chmod a+w /var/www/html 2>/dev/null || true
    # 已存在的 .htaccess 允许覆盖（伪静态规则重写）
    if [ -f /var/www/html/.htaccess ]; then
        chmod a+rw /var/www/html/.htaccess 2>/dev/null || true
    fi
fi

# zb_users 需可写：安装向导写 c_option.php、Z-Blog 缓存/日志。
# zb_users/upload 若为独立挂载点，同样被此语句覆盖到。
if [ -d /var/www/html/zb_users ]; then
    chmod -R a+rwX /var/www/html/zb_users 2>/dev/null || true
fi

# 可选开关：TS12_INDEXES=on
#   上游 php:apache 自带 Options -Indexes（禁目录列表）→ 目录里没有 index.html/index.php 时
#   Apache 直接回 403 Forbidden，而不是列出目录。纯静态站若把 index.html 放在子目录里，
#   访问根路径就会撞上这个 403。开这个开关即改为列出目录，便于确认文件到底在哪一层。
if [ "${TS12_INDEXES:-off}" = "on" ]; then
    printf '%s\n' \
      '<Directory /var/www/html>' \
      '    Options +Indexes' \
      '</Directory>' \
      > /etc/apache2/conf-available/ts12-indexes.conf 2>/dev/null || true
    a2enconf ts12-indexes >/dev/null 2>&1 || true
fi

# php 官方镜像的 docker-php-entrypoint 会处理 apache2-foreground。
# 无参数时兜底启动 Apache，避免 compose 未传 CMD 导致容器空转退出。
if [ "$#" -eq 0 ]; then
    set -- apache2-foreground
fi
exec docker-php-entrypoint "$@"
