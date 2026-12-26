# Developer setup

## Prepare a dedicated VM

Use a fresh Linux VM with the skawakam account, rootful Docker Engine, Docker Compose v2, Git, GNU Make, OpenSSL, curl and internet access for builds. Confirm `docker version` and `docker compose version` work as the project user.

Before creating any volumes, configure the VM's Docker daemon. The example uses the rootful daemon's data-root setting, which affects **every project on that daemon**. Changing it on a populated host can make existing images, containers and volumes inaccessible. Use a dedicated VM. If daemon.json already exists, merge the setting manually and preserve other keys.

From the cloned repository root, on a fresh VM with no daemon.json:

```sh
sudo install -d -m 0711 /home/skawakam/data
sudo install -d /etc/docker
sudo cp -n srcs/tools/daemon.json.example /etc/docker/daemon.json
sudo dockerd --validate --config-file=/etc/docker/daemon.json
sudo systemctl restart docker
docker info --format '{{.DockerRootDir}}'
```

Expect /home/skawakam/data/docker. In the browser machine's /etc/hosts, map skawakam.42.fr to the VM address. For a browser inside the VM, add this line:

```text
127.0.0.1 skawakam.42.fr
```

For a browser on another machine, use the reachable VM IP both in that hosts entry and in NGINX_BIND_IP in srcs/.env.

## Build and launch

Run `make setup` to copy srcs/.env.example if needed, generate missing random passwords and create the local certificate and key. Review srcs/.env before the first installation. Set real contact email addresses if needed. Use simple unquoted values for DOMAIN_NAME and NGINX_BIND_IP. Keep WP_OWNER free of the substring admin in any case. The two WordPress passwords seed new accounts. Database passwords are applied at startup. Keep secrets and .env out of Git.

```sh
make
make ps
make check
make check-storage
```

The first start may take a few seconds after Compose returns. The equivalent launch after setup is `docker compose -f srcs/docker-compose.yml up --build -d`. Use `make build` to rebuild images, `make logs` for recent logs, and `make re` to recreate containers. The site URL is set from DOMAIN_NAME on startup. Changing a live domain may also require migration of embedded links in posts.

## Data and maintenance

| Named volume | Container path | Host path on this VM |
| --- | --- | --- |
| inception_mariadb_data | /var/lib/mysql | /home/skawakam/data/docker/volumes/inception_mariadb_data/_data |
| inception_wordpress_data | /var/www/html | /home/skawakam/data/docker/volumes/inception_wordpress_data/_data |

```sh
docker volume ls
docker volume inspect inception_mariadb_data inception_wordpress_data
docker compose -f srcs/docker-compose.yml exec wordpress runuser -u www-data -- wp post list
docker compose -f srcs/docker-compose.yml exec mariadb mariadb -u root
```

To verify persistence, create a draft and upload an image, run `make down`, then `make` and check both in the dashboard. Avoid `down -v` because it removes named volumes. Back up both volumes with services stopped and save the associated secrets separately. A fresh VM creates a new site unless you restore data. The WordPress image seeds an empty site directory. Rebuilding it alone does not upgrade a populated site.

## Bonus implementation

The Makefile combines srcs/docker-compose.yml with srcs/bonus.yml. Each extra service has a Dockerfile in srcs/requirements/bonus. Bonus mode selects the cached WordPress build stage, installs the Redis plugin and generates separate FTP and Redis secrets. The Redis password must be lowercase hexadecimal. Redis holds disposable cache data in memory only. The standard stage disables the plugin on return to mandatory mode. Both modes reuse the same two named volumes.

NGINX proxies /portfolio, /status and /adminer/ over the Docker bridge. The monitor checks seven TCP ports on each request. FTP uses explicit TLS with loopback-only ports 2121 and 30000–30005 for passive transfers. Its user is restricted to wp-content/uploads on the shared WordPress volume. To inspect individual services, run:

```sh
docker compose -f srcs/docker-compose.yml -f srcs/bonus.yml ps
docker compose -f srcs/docker-compose.yml -f srcs/bonus.yml logs --tail 20 redis ftp
```
