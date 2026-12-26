FROM debian:bookworm

RUN apt-get update && apt-get install -y --no-install-recommends mariadb-server

COPY tools/entrypoint.sh /usr/local/bin/entrypoint.sh
ENTRYPOINT ["sh", "/usr/local/bin/entrypoint.sh"]
CMD ["mariadbd", "--user=mysql", "--bind-address=0.0.0.0"]

