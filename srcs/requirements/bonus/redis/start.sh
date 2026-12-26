#!/bin/sh
set -eu
password=$(cat /run/secrets/redis_password)
case "$password" in ''|*[!a-f0-9]*) exit 1 ;; esac
umask 077
printf 'requirepass %s\n' "$password" > /run/redis.conf
chown redis:redis /run/redis.conf
exec setpriv --reuid=redis --regid=redis --init-groups redis-server /run/redis.conf \
    --save "" --appendonly no --maxmemory 64mb --maxmemory-policy allkeys-lru
