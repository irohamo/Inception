*This project has been created as part of the 42 curriculum by skawakam.*

# Inception

## Description

Inception runs a WordPress site in a Linux virtual machine. Docker Compose builds three Debian Bookworm images from local Dockerfiles. NGINX is the only published service. It handles HTTPS on port 443 with TLS 1.2 or 1.3 and serves static files from a read-only view of the site volume.

## Instructions

On a fresh VM, follow [DEV_DOC.md](DEV_DOC.md) first to configure Docker storage and local name resolution. From the repository root, run `make`, then `make check` and `make check-storage`. Visit [the site](https://skawakam.42.fr). Run `make down` to remove the containers and network while preserving data. See [USER_DOC.md](USER_DOC.md) for login and daily operations.

After startup, [check the services and database](DEV_DOC.md#サービス構成と動作確認) and [test WordPress in a browser](USER_DOC.md#wordpressの動作確認). Both walkthroughs are in Japanese.

## Project description

The Makefile prepares local configuration and runs srcs/docker-compose.yml. Under srcs/requirements, nginx/conf routes PHP requests to wordpress:9000 via FastCGI. The wordpress image includes PHP-FPM, WordPress and WP-CLI. Its startup script waits for a database connection, installs the site if needed and creates a subscriber. The mariadb startup script provisions the application database and grants access to its dedicated account. Only WordPress needs both the site files and database access.

| Choice | Reason |
| --- | --- |
| Virtual machines vs Docker | The VM runs its own kernel. Containers share that kernel and isolate the three services, each with its own main process. |
| Secrets vs environment variables | Compose reads non-sensitive settings from .env. Secrets appear as files only in the services that need them. Host files still require protection. |
| Docker network vs host network | A bridge provides service names and separate network namespaces. Host networking shares the host network namespace. Only NGINX publishes a port. |
| Docker volumes vs bind mounts | Docker manages the two named volumes independently of containers. Bind mounts map chosen host paths directly. The dedicated VM uses Docker's data-root to place volumes under /home/skawakam/data. |

## Resources

- [Docker Compose networking](https://docs.docker.com/compose/how-tos/networking/) and [volumes](https://docs.docker.com/engine/storage/volumes/)
- [Docker daemon storage](https://docs.docker.com/engine/daemon/) and [Compose secrets](https://docs.docker.com/compose/how-tos/use-secrets/)
- [NGINX FastCGI](https://nginx.org/en/docs/http/ngx_http_fastcgi_module.html) and [PHP-FPM configuration](https://www.php.net/manual/en/install.fpm.configuration.php)
- [MariaDB documentation](https://mariadb.com/docs/) and [WP-CLI commands](https://developer.wordpress.org/cli/commands/)

AI assisted with learning Docker and SQL, debugging startup errors, implementing the startup scripts, Dockerfiles, Compose integration, Makefile and documentation, and checking local HTTPS and data persistence.

## Bonus

Run `make bonus` to build eight containers. The optional Compose overlay adds a Redis object cache, an explicit FTPS server sharing WordPress uploads, a static portfolio, Adminer and an internal TCP monitor. The monitor helps isolate a failed service without mounting the Docker socket. Run `make bonus-check` after initialization. Run `make` to return to three services.

See [Redis Object Cache](https://wordpress.org/plugins/redis-cache/), [Adminer](https://www.adminer.org/) and [pyftpdlib](https://pyftpdlib.readthedocs.io/). AI also helped implement and test the bonus services.
