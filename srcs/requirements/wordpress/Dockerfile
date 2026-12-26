FROM debian:bookworm AS base

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl php8.2-cli php8.2-fpm php8.2-mysql \
    php8.2-curl php8.2-gd php8.2-mbstring php8.2-xml php8.2-zip \
    && rm -rf /var/lib/apt/lists/*

ARG WP_VERSION=7.2
ARG WP_CLI_VERSION=3.0.1
RUN curl -fsSL --retry 3 "https://github.com/wp-cli/wp-cli/releases/download/v${WP_CLI_VERSION}/wp-cli-${WP_CLI_VERSION}.phar" -o /usr/local/bin/wp \
    && chmod +x /usr/local/bin/wp \
    && wp --allow-root --version \
    && curl -fsSL --retry 3 "https://wordpress.org/wordpress-${WP_VERSION}.tar.gz" -o /tmp/wp.tar.gz \
    && tar -xzf /tmp/wp.tar.gz -C /usr/src \
    && rm /tmp/wp.tar.gz

RUN mkdir -p /run/php

COPY conf/zz-inception.conf /etc/php/8.2/fpm/pool.d/zz-inception.conf
COPY tools/entrypoint.sh /usr/local/bin/entrypoint.sh

WORKDIR /var/www/html
ENTRYPOINT ["sh", "/usr/local/bin/entrypoint.sh"]
CMD ["php-fpm8.2", "-F"]

FROM base AS cached
RUN apt-get update && apt-get install -y --no-install-recommends php-redis unzip \
    && curl -fsSL --retry 3 https://downloads.wordpress.org/plugin/redis-cache.3.1.2.zip -o /tmp/cache.zip \
    && unzip -q /tmp/cache.zip -d /usr/src && rm /tmp/cache.zip

FROM base AS standard
