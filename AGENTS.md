# TS12 · PHP 格式网站

> 本目录只放 PHP 网站容器（Z-BlogPHP / Lychee / phpMyAdmin 等）的镜像构建文件。
> 部署规范统一按 `TS03-部署运维/04_Docker规范.md` 执行；站点代码与数据库均不进镜像。

## 目录内容

| 文件 | 作用 |
| --- | --- |
| `Dockerfile` | PHP + Apache + mysqli/pdo_mysql/gd/zip/intl/mbstring/exif/bcmath/opcache；PHP 版本由 `ARG PHP_VERSION` 参数化（默认 8.1）；`<Directory /var/www/html>` 同时开 `AllowOverride All` 与 `Options FollowSymLinks` |
| `docker-compose.yml` | bridge 网络、双层挂载（整站 + upload 子目录覆盖）、`unless-stopped`、日志 `10m×3`（群晖 Container Manager 默认识别此文件名） |
| `docker-compose.multi.yml` | 多站点模板：同一镜像起多个容器，公共段用 YAML 锚点 `x-php-web` 抽取，每个 service 用 `<<: *php-web` 继承，只写 `container_name` / `volumes` / `ports` 差异 |
| `多站点部署说明.md` | 多站点规矩：一站一库（MariaDB 独立库 + `c_option.php` 配置）、目录与权限前提、首装流程、端口占用、备份与常见坑；另含 HTML/PHP 双栈、静态管理中心与伪静态、PHP 8.1/8.2 三节 |
| `.env.example` | GHCR 镜像名、挂载路径与端口模板，复制为 `.env` 后填写 |
| `.github/workflows/docker-publish.yml` | push main/master 或 `v*` tag 时构建并推 GHCR；矩阵构建 8.1 / 8.2，`latest` 固定指 8.1，`v*` tag 给 8.2 |
| `.dockerignore` | 构建时排除仓库元数据、整站副本与 `.env` |
| `ts12-entrypoint.sh` | 容器启动时以 root 为挂载目录补权限：整站 `a+rX`、`zb_users` `a+rwX`、站点根 `a+w` |
| `README.md` | 面向使用者的部署说明：镜像地址、快速开始、双层挂载、环境变量、本地构建 |

## 关键约定

- **挂载目标路径必须唯一（铁律）**：同一容器内两条 volumes 的**容器内目标路径不能相同** —— Docker 是后者覆盖前者（不报错）。典型事故：`- "…/Css:/var/www/html"` 把整站顶掉 → 容器里 web 根变成 CSS 目录 → 无 index 文件 → Apache 403 Forbidden（上游 `docker-php.conf` 带 `Options -Indexes`）。共享资源一律挂子路径（如 `:/var/www/html/Css`）。定位：`docker exec <容器> ls -la /var/www/html`。
## 飞牛部署实况

- 飞牛 fnOS：`172.18.8.250`，Web 面板 `5666`，SSH `22`，用户 `samge_ts`（Administrators 组）。
- `docker` 命令要 `sudo`，且**密码管道只作用于管道右边那一条命令** → 必须写成
  `echo '<pw>' | sudo -S bash -c "cd '<目录>' && docker compose up -d"`，直接 `sudo -S cd X && docker compose` 会静默不执行。
- 站点实际落在 `/vol1/@team/【とDockerと】/T00-SamGe/`：`T01-Home`(8061) / `T02-Icons`(8062) / `T03-Photos`(8063) / `T04-Novel`(8064) / `T05-Game`(8065) / `T00-Common`（共享资源）。实际编排文件是该目录下的 `docker-compose.yml`（端口用 8061–8066，与仓库模板的 8081–8086 不同）。
- 共享资源库：`T00-Common/static/` → 各站挂到 `/var/www/html/static`，页面用 `/static/...` 绝对路径引用。**字体必须与引用它的 CSS 同目录**（CSS 里是 `url("ByLz.Vip.woff2")` 这类相对引用）。
- 三个静态站：T01-Home（相对引用改 `/static/`）、T02-Icons（原 `/Html/...` 绝对引用改 `/static/`）、T05-Game（自带头像/css/js/yxmb 等站级资源，只把 `ByLz/` 抽到共享库）。
- `T03-Photos` / `T04-Novel` 是 Z-BlogPHP 站，`c_option.php` 仍是安装向导默认值（`localhost` / `root`）→ **尚未装完**，且两站库未分离（一站一库未落实）。
- 备份统一放 `T00-SamGe/_backup/<日期>/`，不要留在站点目录里（会被当资源访问）。

## 飞牛上的操作坑

- 飞牛上的 compose 是 **CRLF** 换行 → `sed` 正则不要用 `$` 锚点（`sed -i '/pattern/d'` 不带锚点才匹配得到）。
- 通过 paramiko 远程执行时，`curl -w '%{http_code}'` 里的 `%` 要写成 `%%{http_code}`，否则被上层格式化吞掉。
- 校验容器里 web 根的真实内容用 `docker exec <容器> ls -la /var/www/html`——挂载覆盖问题在这里一眼可见。

- **双层挂载**：`volumes` 第一条挂整站到 `/var/www/html`，第二条把独立目录挂到 `/var/www/html/zb_users/upload`。Docker 按最长路径优先挂载，与书写顺序无关；内层内容遮蔽外层同路径。
- **upload 历史文件**：内层挂载生效后，原整站里 `zb_users/upload` 的内容会被遮蔽。首次启动前必须把历史文件复制到 `UPLOAD_DIR`，否则附件 404。
- **数据库连接**：镜像内无数据库。容器走 bridge，站点 `c_option.php` 的 `ZC_MYSQL_SERVER` 必须填群晖 IP `172.18.8.248`（不能用 `localhost` / `host.docker.internal`，飞牛上后者指向飞牛自身）。
- **挂载目录权限（免 chown）**：Apache 不能以 root 运行（AH00526 崩溃），故 worker 保持 `www-data`(uid 33)；改由 `ts12-entrypoint.sh` 在容器启动时以 root 对挂载目录 chmod（整站 `a+rX`、`zb_users` 含 upload `a+rwX`），使 uid 33 可读写。compose 的 `user: "0:0"` 是 chmod 生效前提，勿删。群晖/飞牛都不必逐台 chown。端口不直接暴露公网。
- **PHP 版本参数化**：Dockerfile 用 `ARG PHP_VERSION`，默认 8.1；Actions 矩阵出 `:8.1` / `:8.2`，`:latest` 固定指 8.1（改 latest 会影响所有用 latest 的容器），`v*` tag 给 8.2。
- **首页优先级**：Apache 上游配置为 `DirectoryIndex disabled` + `DirectoryIndex index.php index.html` → 同目录 `index.php` 优先于 `index.html`；纯静态站不得在站点根放 `index.php`。
- **站点根可写**：静态管理中心（STACentre）把 `.htaccess` 写到站点根（`$zbp->path . '.htaccess'`），且用 `@file_put_contents` 静默失败 → entrypoint 须 `chmod a+w /var/www/html` 并把已存在 `.htaccess` 置 `a+rw`。
- **mod_rewrite 三件套**：`mod_rewrite` 模块 + `AllowOverride All` + `Options FollowSymLinks`，缺 `FollowSymLinks` 会 500（`Options FollowSymLinks is off which implies that RewriteRule directive is forbidden`）。
- **静态站 403 Forbidden**：上游 `docker-php.conf` 带 `Options -Indexes` ＋ `DirectoryIndex index.php index.html` → web 根没有 index 文件即 403（非目录列表）。`index.html` 必须放站点挂载目录最外层；`TS12_INDEXES=on` 由 entrypoint 生成 `<Directory /var/www/html> Options +Indexes` 改为列目录（默认关闭）。
- **构建/分发**：GHCR 为唯一分发渠道，`.github/workflows/docker-publish.yml` 自动构建推送，compose 直接 `image:` 拉取。GitHub 用户名/仓库名只需在 `.env` 的 `GHCR_IMAGE` 填一次（小写）。
- **GHCR 拉取**：仓库与镜像包均已公开，群晖/飞牛 `docker compose up -d` 直接匿名拉取 `ghcr.io/s2662939/zblogphp:8.1`，无需 `docker login` / PAT。
