# zblogphp · PHP 网站容器镜像

一个只提供 **PHP 8.1 / 8.2 + Apache 运行环境**的 Docker 镜像，用于挂载并运行现有的 Z-BlogPHP 站点（同时兼容纯 HTML、Lychee、phpMyAdmin 等 PHP 站点）。**镜像内不含任何站点代码、附件或数据库凭据**——全部走挂载目录，数据库复用群晖现有 MariaDB。

镜像由 GitHub Actions 自动构建并推送到 GHCR，仓库与镜像包均已公开，拉取**无需登录、无需 PAT**。

## 镜像

| 项 | 值 |
|---|---|
| 地址 | `ghcr.io/s2662939/zblogphp:8.1`（另有 `:8.2`、`:latest`） |
| 运行时 | PHP 8.1 / 8.2 + Apache（mod_php） |
| 已装扩展 | mysqli、pdo_mysql、gd、zip、intl、mbstring、exif、bcmath、opcache |
| 伪静态 | 已启用 `mod_rewrite` + `AllowOverride All` + `Options FollowSymLinks`，支持 `.htaccess` |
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

## 多站点（同一镜像起多个容器）

一个镜像起多个容器，每个容器一个独立站点——改 **服务名**、**容器名**、**挂载目录**、**端口** 四处，其余复用。

站点统一放在 `/vol1/@team/【とDockerと】/T00-SamGe/` 下，一个站一个文件夹，文件夹里分「整站」与「附件」两处：

```
/vol1/@team/【とDockerと】/T00-SamGe/
├─ T01-Home/    ├─ Z-BlogPHP/   ├─ upload/
├─ T02-Icons/   ├─ Z-BlogPHP/   ├─ upload/
├─ T03-Photos/  ├─ Z-BlogPHP/   ├─ upload/
├─ T04-Novel/   ├─ Z-BlogPHP/   ├─ upload/
├─ T05-Game/    ├─ Z-BlogPHP/   ├─ upload/
└─ T06-Spare/   ├─ Z-BlogPHP/   └─ upload/     ← 备用位，compose 段默认注释
```

`docker-compose.multi.yml` 已写好这 6 段：

```yaml
x-php-web: &php-web
  image: ghcr.io/s2662939/zblogphp:8.1
  pull_policy: always
  restart: unless-stopped
  user: "0:0"
  environment:
    - TZ=Asia/Shanghai
  logging:
    driver: json-file
    options:
      max-size: "10m"
      max-file: "3"

services:
  T01-Home:
    <<: *php-web
    container_name: T01-Home
    volumes:
      - "/vol1/@team/【とDockerと】/T00-SamGe/T01-Home/Z-BlogPHP:/var/www/html"
      - "/vol1/@team/【とDockerと】/T00-SamGe/T01-Home/upload:/var/www/html/zb_users/upload"
      - "/vol1/@team/【とDockerと】/T00-SamGe/T00-Common:/var/www/html/zb_users/common"   # 公共目录：所有站共享同一份文件
    ports:
      - "8081:80"

  T02-Icons:                  # ← 复制这一段改四处即可加站
    <<: *php-web
    container_name: T02-Icons
    volumes:
      - "/vol1/@team/【とDockerと】/T00-SamGe/T02-Icons/Z-BlogPHP:/var/www/html"
      - "/vol1/@team/【とDockerと】/T00-SamGe/T02-Icons/upload:/var/www/html/zb_users/upload"
    ports:
      - "8082:80"
```

**公共目录** `/vol1/@team/【とDockerと】/T00-SamGe/T00-Common` 挂给所有站，容器内路径固定 `/var/www/html/zb_users/common`（程序里用绝对路径引用）。各站看到的是同一份文件，任一站改动其它站立即可见。放在 `zb_users` 下是为了继承 entrypoint 的 `a+rwX` 授权，www-data 可读写；不想被外网直连就在里面放个 `.htaccess` 写 `Require all denied`（镜像已开 `AllowOverride All`）。

端口分配：8081=T01-Home、8082=T02-Icons、8083=T03-Photos、8084=T04-Novel、8085=T05-Game、8086=T06-Spare（备用）；8080 是现役 T02-Photos 占着，迁移后可回收。

> ⚠️ **同一容器内，挂载的容器内目标路径必须唯一。** 两条 volumes 目标相同就是后者覆盖前者 —— 把 `…/Css:/var/www/html` 和整站挂在一起，整站会被顶掉，容器里 web 根变成 CSS 目录，访问直接 **403 Forbidden**。共享资源请挂到子路径（`/var/www/html/Css`）。

> ⚠️ **目录和端口分开还不够，数据库也要一站一库。** 镜像内无数据库，Z-Blog 的库配置写在各自站点目录的 `zb_users/c_option.php` 里；两个站点若指向同一个库，就是同一批 `zbp_*` 表，内容互相覆盖。建库 SQL、安装流程、权限要求见 `多站点部署说明.md`。

## HTML 站与 PHP 站共存

同一个镜像既能跑纯 HTML 站，也能跑 Z-BlogPHP 站，不用分两套镜像。

上游 `php:8.x-apache` 的 Apache 配置是：

```
DirectoryIndex disabled
DirectoryIndex index.php index.html
```

→ **同一目录里 `index.php` 优先于 `index.html`**。

| 站点类型 | 站点根里有什么 | 访问 `http://<IP>:<端口>/` 得到 |
| --- | --- | --- |
| 纯 HTML 站 | 只有 `index.html` | `index.html` ✅ |
| Z-BlogPHP 站 | 有 `index.php` | `index.php` ✅ |
| 两者同层 | 两个都有 | `index.php`（HTML 被顶掉） |

HTML5 / HTML4 无差别，Apache 只按扩展名交给静态模块。纯静态站不需要数据库，站点根没有 `zb_users/` 也能出页面。

> 静态站若把资源写成绝对路径（如 `/TZ_Icons/Css/ico.css`），站点根 = web 根 `/var/www/html`：要么把整个文件夹挂进去、访问 `/TZ_Icons/`；要么把 `index.html` 提到挂载目录最外层、访问 `/`。详见 `多站点部署说明.md` 第九节。

## 静态管理中心（伪静态）

Z-BlogPHP 后台的静态管理中心插件（`/zb_users/plugin/STACentre/main.php`）把伪静态规则写进**站点根目录**的 `.htaccess`。三个要点：

1. 插件用 `@file_put_contents(...)` 写入，**写失败不报错**——根目录不可写时界面表现为「点了没反应」。
2. **index.php 式伪静态在 Apache / IIS 下不用生成伪静态规则**，最省事，推荐。
3. 真要用「伪静态」，三样缺一不可：`mod_rewrite` ✅、`AllowOverride All` ✅、`Options FollowSymLinks` ✅（本镜像全部已配）。缺最后一项会 500（`Options FollowSymLinks is off which implies that RewriteRule directive is forbidden`）。

entrypoint 启动时会 `chmod a+w /var/www/html`，并把已存在的 `.htaccess` 置 `a+rw`，保证插件能创建/覆盖规则文件。

## PHP 版本

| tag | PHP | 说明 |
|---|---|---|
| `ghcr.io/s2662939/zblogphp:8.1` | 8.1 | 默认；`:latest` 也指这个 |
| `ghcr.io/s2662939/zblogphp:8.2` | 8.2 | Z-BlogPHP 1.7.3（2023-06-15）起正式支持 |

换版本只改 compose 的 `image:` 行。镜像**不含 Z-BlogPHP 代码**，只提供 php + apache 运行时，升 PHP 不动站点文件。两版扩展列表一致，换版本不用重配。

## 环境变量

| 变量 | 默认值 | 说明 |
|---|---|---|
| `GHCR_IMAGE` | `ghcr.io/s2662939/zblogphp:8.1` | 镜像地址（要 PHP 8.2 就写 `:8.2`） |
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
| `Dockerfile` | 镜像构建定义（PHP 版本由 `ARG PHP_VERSION` 参数化，默认 8.1） |
| `docker-compose.yml` | 部署编排（bridge、双层挂载、端口、日志） |
| `docker-compose.multi.yml` | 多站点编排模板：同一镜像起多个容器，各挂各的目录、各占各的端口 |
| `多站点部署说明.md` | 多站点规矩：一站一库、目录/权限/首装流程、备份与常见坑 |
| `.env.example` | 环境变量模板 |
| `.dockerignore` | 构建时排除站点副本与敏感文件 |
| `.github/workflows/docker-publish.yml` | push main/master 或 `v*` tag 时构建并推 GHCR；矩阵出 `:8.1` / `:8.2` |
| `ts12-entrypoint.sh` | 容器启动时为挂载目录补权限（整站可读、`zb_users` 可写、站点根可写） |
| `AGENTS.md` | 项目内部约定 |

## 注意

- **挂载目录权限（免 chown）**：容器启动时由 entrypoint 以 root 对挂载目录执行 `chmod`（整站 `a+rX`、`zb_users` 含 upload `a+rwX`），使 Apache worker（`www-data` uid 33）可读写任意属主的 NAS 文件，**群晖/飞牛都无需逐台 chown**，不会出现 `Permission denied`。注意 Apache 本身不能以 root 运行（会触发 AH00526 崩溃），因此 worker 保持 `www-data`，只靠启动时的 chmod 授权；compose 的 `user: "0:0"` 让容器进程为 root，是 chmod 生效的前提。建议仅在内网受信任环境使用，端口不直接暴露公网。
- **首页优先级**：Apache 用 `index.php index.html`，同目录两者并存时 `index.php` 抢先；纯静态站别在站点根放 `index.php`。
- **静态站 403 Forbidden**：web 根下没有 `index.html` 时，上游自带的 `Options -Indexes` 会让 Apache 直接回 403。把 `index.html` 放到站点挂载目录最外层；或加环境变量 `TS12_INDEXES=on` 改为列目录自查。
- **日志**：`json-file` 驱动，单文件上限 10 MB、保留 3 个。
- GitHub 规则：已设为 public 的包不可改回 private。
