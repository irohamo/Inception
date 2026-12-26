#!/bin/sh
set -eu
domain=$(sed -n 's/^DOMAIN_NAME=//p' srcs/.env)
ip=$(sed -n 's/^NGINX_BIND_IP=//p' srcs/.env)
curl --noproxy '*' --fail --silent --show-error --retry 5 --retry-connrefused \
    --resolve "$domain:443:${ip:-127.0.0.1}" --cacert "secrets/$domain.crt" \
    -o /dev/null -w 'HTTPS %{http_code}\n' "https://$domain${1:-/}"
