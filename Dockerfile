# TS12 · PHP 网站运行环境镜像
# 覆盖：Z-BlogPHP 1.7.5 / Lychee / phpMyAdmin 5.2.2
# 镜像只提供运行时；站点代码、数据库配置、附件全部走挂载目录。
# 不含数据库、不含 Python/requests（那是青龙容器的事）。
ARG PHP_VERSION=8.1
FROM php:${PHP_VERSION}-apache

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
      '    Options FollowSymLinks' \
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

# 4) 启动时补齐挂载目录权限 —— NAS 挂载目录免逐台 chown
#    Apache 不能以 root 运行（会触发 AH00526 并崩溃）；worker 仍为 www-data(uid 33)。
#    改为由 entrypoint 在容器启动时以 root 对挂载目录 chmod，让 uid 33 可读写。
#    容器需以 root 启动（compose 的 user: "0:0"），chmod 才对非属主文件生效。
COPY ts12-entrypoint.sh /usr/local/bin/ts12-entrypoint.sh
RUN chmod +x /usr/local/bin/ts12-entrypoint.sh
ENTRYPOINT ["/usr/local/bin/ts12-entrypoint.sh"]
CMD ["apache2-foreground"]

EXPOSE 80
