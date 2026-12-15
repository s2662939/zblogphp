# TS12 · PHP 格式网站

> 本目录只放 PHP 网站容器（Z-BlogPHP / Lychee / phpMyAdmin 等）的镜像构建文件。
> 部署规范统一按 `TS03-部署运维/04_Docker规范.md` 执行；站点代码与数据库均不进镜像。

## 目录内容

| 文件 | 作用 |
| --- | --- |
| `Dockerfile` | PHP 8.1 + Apache + mysqli/pdo_mysql/gd/zip/intl/mbstring/exif/bcmath/opcache，允许 `.htaccess` 伪静态 |
| `docker-compose.yml` | bridge 网络、双层挂载（整站 + upload 子目录覆盖）、`unless-stopped`、日志 `10m×3`（群晖 Container Manager 默认识别此文件名） |
| `.env.example` | GHCR 镜像名、挂载路径与端口模板，复制为 `.env` 后填写 |
| `.github/workflows/docker-publish.yml` | push main/master 或 `v*` tag 时构建并推 GHCR |
| `.dockerignore` | 构建时排除仓库元数据、整站副本与 `.env` |
| `README.md` | 面向使用者的部署说明：镜像地址、快速开始、双层挂载、环境变量、本地构建 |

## 关键约定

- **双层挂载**：`volumes` 第一条挂整站到 `/var/www/html`，第二条把独立目录挂到 `/var/www/html/zb_users/upload`。Docker 按最长路径优先挂载，与书写顺序无关；内层内容遮蔽外层同路径。
- **upload 历史文件**：内层挂载生效后，原整站里 `zb_users/upload` 的内容会被遮蔽。首次启动前必须把历史文件复制到 `UPLOAD_DIR`，否则附件 404。
- **数据库连接**：镜像内无数据库。容器走 bridge，站点 `c_option.php` 的 `ZC_MYSQL_SERVER` 必须填群晖 IP `172.18.8.248`（不能用 `localhost` / `host.docker.internal`，飞牛上后者指向飞牛自身）。
- **挂载目录权限（免 chown）**：Apache 不能以 root 运行（AH00526 崩溃），故 worker 保持 `www-data`(uid 33)；改由 `ts12-entrypoint.sh` 在容器启动时以 root 对挂载目录 chmod（整站 `a+rX`、`zb_users` 含 upload `a+rwX`），使 uid 33 可读写。compose 的 `user: "0:0"` 是 chmod 生效前提，勿删。群晖/飞牛都不必逐台 chown。端口不直接暴露公网。
- **构建/分发**：GHCR 为唯一分发渠道，`.github/workflows/docker-publish.yml` 自动构建推送，compose 直接 `image:` 拉取。GitHub 用户名/仓库名只需在 `.env` 的 `GHCR_IMAGE` 填一次（小写）。
- **GHCR 拉取**：仓库与镜像包均已公开，群晖/飞牛 `docker compose up -d` 直接匿名拉取 `ghcr.io/s2662939/zblogphp:8.1`，无需 `docker login` / PAT。
