# TS12 · PHP 网站运行环境镜像
# 覆盖：Z-BlogPHP 1.7.5 / Lychee / phpMyAdmin 5.2.2
# 镜像只提供运行时；站点代码、数据库配置、附件全部走挂载目录。
# 不含数据库、不含 Python/requests（那是青龙容器的事）。
FROM php:8.1-apache

ENV TZ=Asia/Shanghai \
    DEBIAN_FRONTEND=noninteractive

# 1) 系统依赖 + PHP 扩展
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        libfreetype6-dev \
        libjpeg62-turbo-dev \
        libpng-dev \
        libwebp-dev \
        libzip-dev \
        libicu-dev \
        libonig-dev \
    ; \
    docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp; \
    docker-php-ext-install -j"$(nproc)" \
        mysqli pdo_mysql gd zip intl mbstring exif bcmath opcache; \
    a2enmod rewrite headers; \
    rm -rf /var/lib/apt/lists/*

# 2) Apache 允许 .htaccess —— Z-Blog 伪静态依赖
RUN printf '%s\n' \
      '<Directory /var/www/html>' \
      '    AllowOverride All' \
      '    Require all granted' \
      '</Directory>' \
      > /etc/apache2/conf-available/ts12-allowoverride.conf \
    && a2enconf ts12-allowoverride

# 3) PHP 运行参数
RUN printf '%s\n' \
      'date.timezone=Asia/Shanghai' \
      'upload_max_filesize=64M' \
      'post_max_size=64M' \
      'memory_limit=256M' \
      'max_execution_time=300' \
      'opcache.enable=1' \
      > /usr/local/etc/php/conf.d/zz-ts12.ini

# 4) Apache worker 以 root 运行 —— NAS 挂载目录免逐台 chown
#    默认 www-data(uid 33) 读不到群晖/飞牛上属主非 33 的挂载文件（Permission denied）。
#    改 root 后，任何宿主机挂载目录都能读写，无需在每台机器上 chown；
#    compose 的 user: "0:0" 只影响容器进程，Apache 会重新 drop 到 envvars 指定的用户，
#    因此必须在此处改 envvars 才真正生效。
RUN printf '\nexport APACHE_RUN_USER=root\nexport APACHE_RUN_GROUP=root\n' \
      >> /etc/apache2/envvars \
    && tail -n 4 /etc/apache2/envvars

EXPOSE 80
