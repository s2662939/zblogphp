# zblogphp · PHP 网站容器镜像

一个只提供 **PHP 8.1 + Apache 运行环境**的 Docker 镜像，用于挂载并运行现有的 Z-BlogPHP 站点（同时兼容纯 HTML、Lychee、phpMyAdmin 等 PHP 站点）。**镜像内不含任何站点代码、附件或数据库凭据**——全部走挂载目录，数据库复用群晖现有 MariaDB。

镜像由 GitHub Actions 自动构建并推送到 GHCR，仓库与镜像包均已公开，拉取**无需登录、无需 PAT**。

## 镜像

| 项 | 值 |
|---|---|
| 地址 | `ghcr.io/s2662939/zblogphp:8.1`（另有 `:latest`） |
| 运行时 | PHP 8.1 + Apache（mod_php） |
| 已装扩展 | mysqli、pdo_mysql、gd、zip、intl、mbstring、exif、bcmath、opcache |
| 伪静态 | 已启用 `mod_rewrite` + `AllowOverride All`，支持 `.htaccess` |
| 架构 | linux/amd64 |

## 快速开始

### 1. 准备目录

在宿主机（群晖 / 飞牛）上准备两个目录：

- **站点目录**：Z-BlogPHP 整站根目录（含 `zb_users/c_option.php`）
- **附件目录**：用于独立存放 `zb_users/upload` 的内容

```bash
mkdir -p /volume1/docker/php-web/uploads
```

> ⚠️ **首次启动前必须迁移历史附件**：把原站点 `zb_users/upload` 里的所有文件复制到附件目录，否则内层挂载生效后原附件被遮蔽，全站图片 404。

```bash
cp -a /volume1/web/www.bylz.vip/zb_users/upload/. /volume1/docker/php-web/uploads/
```

### 2. 配置数据库地址

编辑站点目录里的 `zb_users/c_option.php`，把：

```php
'ZC_MYSQL_SERVER' => 'localhost',
```

改为群晖的 IP：

```php
'ZC_MYSQL_SERVER' => '172.18.8.248',
```

> 容器内 `localhost` 指向容器自身，不是群晖；`host.docker.internal` 在飞牛上指向飞牛自身，都不适用。写死群晖 IP 才能群晖/飞牛通吃。

### 3. 启动

`docker-compose.yml` 里所有变量都带默认值，可直接启动；路径不同就复制 `.env.example` 为 `.env` 再改：

```bash
cp .env.example .env
# 编辑 .env：SITE_DIR / UPLOAD_DIR / WEB_PORT
docker compose up -d
```

群晖 Container Manager 可直接导入本目录作为项目。容器内站点监听 80，对外映射宿主机 **8080**（80 已被群晖 Web Station 占用）。

## 双层挂载说明

```yaml
volumes:
  - ${SITE_DIR}:/var/www/html
  - ${UPLOAD_DIR}:/var/www/html/zb_users/upload
```

Docker 按最长路径优先挂载，第二条覆盖第一条的同路径子目录。程序仍按 `/zb_users/upload` 读写，无需改动；宿主机上附件落在独立目录，可单独备份/迁移。

## 环境变量

| 变量 | 默认值 | 说明 |
|---|---|---|
| `GHCR_IMAGE` | `ghcr.io/s2662939/zblogphp:8.1` | 镜像地址 |
| `SITE_DIR` | `/volume1/web/www.bylz.vip` | 整站根目录 |
| `UPLOAD_DIR` | `/volume1/docker/php-web/uploads` | upload 独立挂载目录 |
| `WEB_PORT` | `8080` | 宿主机对外端口 |

## 本地构建（可选）

无需构建即可拉取使用。若要自己构建：

```bash
# 注释 docker-compose.yml 里的 image 行，放开 build / image 两行
docker compose build
docker compose up -d
```

## 文件清单

| 文件 | 作用 |
|---|---|
| `Dockerfile` | 镜像构建定义（PHP 8.1 + 扩展 + Apache） |
| `docker-compose.yml` | 部署编排（bridge、双层挂载、端口、日志） |
| `.env.example` | 环境变量模板 |
| `.dockerignore` | 构建时排除站点副本与敏感文件 |
| `.github/workflows/docker-publish.yml` | push main/master 或 `v*` tag 时构建并推 GHCR |
| `AGENTS.md` | 项目内部约定 |

## 注意

- **挂载目录权限（免 chown）**：容器启动时由 entrypoint 以 root 对挂载目录执行 `chmod`（整站 `a+rX`、`zb_users` 含 upload `a+rwX`），使 Apache worker（`www-data` uid 33）可读写任意属主的 NAS 文件，**群晖/飞牛都无需逐台 chown**，不会出现 `Permission denied`。注意 Apache 本身不能以 root 运行（会触发 AH00526 崩溃），因此 worker 保持 `www-data`，只靠启动时的 chmod 授权；compose 的 `user: "0:0"` 让容器进程为 root，是 chmod 生效的前提。建议仅在内网受信任环境使用，端口不直接暴露公网。
- **日志**：`json-file` 驱动，单文件上限 10 MB、保留 3 个。
- GitHub 规则：已设为 public 的包不可改回 private。
