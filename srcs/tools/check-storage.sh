#!/bin/sh
set -eu
for volume in inception_mariadb_data inception_wordpress_data; do
    path=$(docker volume inspect -f '{{.Mountpoint}}' "$volume")
    echo "$volume: $path"
    case "$path" in
        /home/skawakam/data/*) ;;
        *) echo "Expected Docker volumes under /home/skawakam/data on the VM" >&2; exit 1 ;;
    esac
done
