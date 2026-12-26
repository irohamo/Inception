#!/bin/sh
set -eu
case "${DOMAIN_NAME:-}" in
    ''|*[!a-zA-Z0-9.-]*) echo "Invalid DOMAIN_NAME" >&2; exit 1 ;;
esac
sed "s/@DOMAIN@/$DOMAIN_NAME/g" /etc/nginx/default.template > /etc/nginx/sites-available/default
if [ "${ENABLE_BONUS:-0}" = 1 ]; then
    mkdir -p /etc/nginx/routes
    cp /etc/nginx/bonus.inc /etc/nginx/routes/
fi
exec "$@"
