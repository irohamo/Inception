#!/bin/sh
set -eu

if [ "${1:-}" != mariadbd ]; then
    exec "$@"
fi

case "${MYSQL_DATABASE:-}" in
    ''|*[!a-zA-Z0-9_]*|mysql|information_schema|performance_schema|sys)
        echo "Invalid or reserved MYSQL_DATABASE" >&2
        exit 1 ;;
esac
case "${MYSQL_USER:-}" in
    ''|*[!a-zA-Z0-9_]*|root|mysql)
        echo "Invalid or reserved MYSQL_USER" >&2
        exit 1 ;;
esac

datadir=/var/lib/mysql
socket=/run/mysqld/mysqld.sock

# 1. Read the two Compose secrets without printing them.
DB_PASSWORD=$(cat /run/secrets/db_password)
DB_ROOT_PASSWORD=$(cat /run/secrets/db_root_password)
if [ -z "$DB_PASSWORD" ] || [ -z "$DB_ROOT_PASSWORD" ]; then
    echo "MariaDB passwords must not be empty" >&2
    exit 1
fi

# 2. mysql needs write access to the data and socket directories.
install -d -o mysql -g mysql -m 0750 "$datadir"
install -d -o mysql -g mysql -m 0755 /run/mysqld

# 3. A new volume may already contain the Debian package's system tables.
if [ ! -d "$datadir/mysql" ]; then
    mariadb-install-db --user=mysql --datadir="$datadir" \
        --auth-root-authentication-method=socket --skip-test-db
fi

# 4. Only accept local socket connections during setup.
mariadbd --user=mysql --datadir="$datadir" --socket="$socket" --skip-networking &
db_pid=$!

stop_temp_server() {
    kill -TERM "$db_pid" 2>/dev/null || true
    wait "$db_pid" || true
}
trap stop_temp_server EXIT
trap 'exit 1' INT TERM

# 5. Wait for an authenticated query to succeed, up to 30 attempts.
attempt=1
until mariadb --protocol=socket --socket="$socket" -u root \
    -e 'SELECT 1' >/dev/null 2>&1
do
    if ! kill -0 "$db_pid" 2>/dev/null || [ "$attempt" -ge 30 ]; then
        echo "MariaDB setup failed after $attempt connection attempts" >&2
        exit 1
    fi
    sleep 1
    attempt=$((attempt + 1))
done
echo "MariaDB is ready for setup"

# 6. Quote single-line secrets for SQL with backslash escapes disabled.
sql_password() {
    case "$1" in
        *'
'*) echo "Passwords must fit on one line" >&2; exit 1 ;;
    esac
    printf '%s' "$1" | sed "s/'/''/g"
}
wp_password=$(sql_password "$DB_PASSWORD")
root_password=$(sql_password "$DB_ROOT_PASSWORD")
# In database-level grants, an unescaped underscore matches any character.
grant_db=$(printf '%s' "$MYSQL_DATABASE" | sed 's/_/\\_/g')

# Keep local socket authentication for subsequent starts.
mariadb --protocol=socket --socket="$socket" -u root <<SQL
SET SESSION sql_mode = 'NO_BACKSLASH_ESCAPES';
CREATE DATABASE IF NOT EXISTS \`$MYSQL_DATABASE\` CHARACTER SET utf8mb4;
CREATE USER IF NOT EXISTS '$MYSQL_USER'@'%' IDENTIFIED BY '$wp_password';
ALTER USER '$MYSQL_USER'@'%' IDENTIFIED BY '$wp_password';
GRANT ALL PRIVILEGES ON \`$grant_db\`.* TO '$MYSQL_USER'@'%';
SET PASSWORD FOR 'root'@'localhost' = PASSWORD('$root_password');
SQL

# 7. Release the data files before starting the normal server.
mariadb-admin --protocol=socket --socket="$socket" -u root shutdown
wait "$db_pid"
trap - EXIT INT TERM

# 8. Replace the shell with the foreground server.
exec "$@"
