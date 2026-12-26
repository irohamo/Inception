#!/bin/sh
set -eu
umask 077
if [ ! -f srcs/.env ]; then
    cp srcs/.env.example srcs/.env
fi
domain=$(sed -n 's/^DOMAIN_NAME=//p' srcs/.env)
case "$domain" in
    ''|*[!a-zA-Z0-9.-]*) echo "Invalid DOMAIN_NAME" >&2; exit 1 ;;
esac

mkdir -p secrets
names="db_password db_root_password wp_owner_password wp_user_password"
if [ "${1:-}" = bonus ]; then
    names="$names ftp_password redis_password"
fi
for name in $names; do
    path="secrets/$name.txt"
    if [ ! -s "$path" ]; then
        openssl rand -hex 24 > "$path"
    fi
    chmod 600 "$path"
done

crt="secrets/$domain.crt"
key="secrets/$domain.key"
if [ ! -s "$crt" ] || [ ! -s "$key" ] || ! openssl x509 -in "$crt" -checkend 86400 -noout >/dev/null; then
    openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
        -subj "/CN=$domain" -addext "subjectAltName=DNS:$domain" \
        -keyout "$key" -out "$crt"
fi
chmod 600 "$key"
