#!/bin/sh
set -eu

if [ "${1:-}" != php-fpm8.2 ]; then
    exec "$@"
fi

install -o www-data -m 400 /run/secrets/db_password /run/php/db_password
export WP_CLI_CACHE_DIR=/tmp/wp-cli-cache
wp_cli() {
    runuser -u www-data -- wp --skip-plugins --skip-themes "$@"
}

# WP-CLI can echo the expanded command, including values read via --prompt.
wp_private() {
    if ! wp_cli "$@" >/dev/null 2>&1; then
        echo "WordPress $1 $2 failed" >&2
        exit 1
    fi
}

chown www-data:www-data .
if [ ! -f wp-includes/version.php ]; then
    runuser -u www-data -- cp -R /usr/src/wordpress/. .
fi

attempt=0
until php -r '
    mysqli_report(MYSQLI_REPORT_OFF);
    exit(@mysqli_connect(getenv("MYSQL_HOST"), getenv("MYSQL_USER"),
        trim(file_get_contents("/run/php/db_password")), getenv("MYSQL_DATABASE")) ? 0 : 1);
'; do
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 30 ]; then
        echo "Cannot connect to MariaDB as the WordPress user" >&2
        exit 1
    fi
    sleep 1
done

if [ ! -f wp-config.php ]; then
    wp_cli config create --dbname="$MYSQL_DATABASE" --dbuser="$MYSQL_USER" \
        --dbhost="$MYSQL_HOST" --skip-check --skip-salts --dbpass='' \
        --extra-php <<'PHP'
define('DISALLOW_FILE_EDIT', true);
PHP
    wp_cli config set DB_PASSWORD 'trim(file_get_contents("/run/php/db_password"))' --raw
    wp_cli config shuffle-salts
    chmod 600 wp-config.php
fi

if [ "${ENABLE_REDIS:-0}" = 1 ]; then
    install -o www-data -m 400 /run/secrets/redis_password /run/php/redis_password
    wp_cli config set WP_REDIS_PASSWORD 'trim(file_get_contents("/run/php/redis_password"))' --raw
    wp_cli config set WP_REDIS_HOST redis
    wp_cli config set WP_REDIS_PREFIX inception_
    wp_cli config set WP_REDIS_DISABLED false --raw
    if [ ! -d wp-content/plugins/redis-cache ]; then
        runuser -u www-data -- cp -R /usr/src/redis-cache wp-content/plugins/
    fi
elif wp_cli config has WP_REDIS_PASSWORD; then
    wp_cli config set WP_REDIS_DISABLED true --raw
    wp_cli config delete WP_REDIS_PASSWORD
    wp_cli plugin deactivate redis-cache
fi

if ! wp_cli core is-installed; then
    wp_private core install --url="$WP_URL" --title="$WP_TITLE" \
        --admin_user="$WP_OWNER" --admin_email="$WP_OWNER_EMAIL" \
        --skip-email --prompt=admin_password < /run/secrets/wp_owner_password
else
    for option in home siteurl; do
        if [ "$(wp_cli option get "$option")" != "$WP_URL" ]; then
            wp_cli option update "$option" "$WP_URL"
        fi
    done
fi
if ! wp_cli user get "$WP_USER" --field=ID >/dev/null 2>&1; then
    wp_private user create "$WP_USER" "$WP_USER_EMAIL" --role=subscriber \
        --prompt=user_pass < /run/secrets/wp_user_password
fi

if [ "${ENABLE_REDIS:-0}" = 1 ]; then
    wp_cli plugin activate redis-cache
    runuser -u www-data -- wp redis enable
fi
exec "$@"
