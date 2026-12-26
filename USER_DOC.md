# Using Inception

NGINX receives HTTPS requests, WordPress runs the blog through PHP-FPM, and MariaDB stores posts, comments and user accounts.

## Start and stop

After the VM setup in [DEV_DOC.md](DEV_DOC.md), open a terminal in the project root.

| Command | Action |
| --- | --- |
| `make` | Build and start the site. Allow a little time for the first installation. |
| `make ps` | Show the three containers. All should be up. |
| `make check` | Check NGINX, list WordPress roles and request the site over HTTPS. Expect HTTP 200. |
| `make logs` | Show recent service messages if a check fails. |
| `make stop` / `make start` | Stop or resume services. |
| `make down` | Remove containers and network, keeping both data volumes. |

## Access

On the configured VM, open [the blog](https://skawakam.42.fr) or [the dashboard](https://skawakam.42.fr/wp-admin/). The local TLS certificate is self-signed. Compare the browser certificate fingerprint with the output below before trusting it.

```sh
openssl x509 -in secrets/skawakam.42.fr.crt -noout -fingerprint -sha256
```

If the browser cannot find the site, check that `getent hosts skawakam.42.fr` returns the configured address. The default address is 127.0.0.1 on the VM. The HTTPS check supplies its own address and can succeed even when the browser's hosts mapping is missing.

## Credentials

The initial administrator is siteowner and the subscriber is reader. Read the appropriate file locally on the VM with `cat secrets/wp_owner_password.txt` or `cat secrets/wp_user_password.txt`. Keep these files private. Change an existing password in the WordPress profile and update your private record. Editing the initial password files alone does not reset existing accounts.

Database credentials are separate. The database service reads db_root_password.txt and shares db_password.txt with WordPress. Keep the secrets directory with the volume backups. Do not publish it or the TLS private key.

## Optional services

Start with `make bonus` and allow WordPress to initialize. Use `make bonus-check` to check Redis and service availability. After stopping, use `make bonus` again to resume all eight services. Use `make` to switch back to the three core services.

- [Portfolio](https://skawakam.42.fr/portfolio) serves a static HTML page.
- [Adminer](https://skawakam.42.fr/adminer/) provides database access. Select MySQL, server mariadb, and use MYSQL_USER and MYSQL_DATABASE from srcs/.env with the password in secrets/db_password.txt.
- [Status](https://skawakam.42.fr/status) reports whether each internal port accepts TCP connections. A false result produces HTTP 503. This does not verify database logins or page content.
- The WordPress Redis plugin caches objects automatically. Check its status under Settings → Redis.
- On the VM, use an FTP client with explicit TLS, passive mode, host skawakam.42.fr, port 2121, user publisher and secrets/ftp_password.txt. Verify the same certificate as HTTPS. The FTP root is the WordPress uploads directory. A transferred file does not automatically create a Media Library record.
