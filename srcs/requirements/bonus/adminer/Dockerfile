FROM debian:bookworm
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl php8.2-cli php8.2-mysql
WORKDIR /srv/adminer
RUN curl -fsSL --retry 3 https://github.com/vrana/adminer/releases/download/v6.3.4/adminer-6.3.4-mysql-en.php -o index.php
USER www-data
CMD ["php", "-S", "0.0.0.0:8080", "-t", "/srv"]
