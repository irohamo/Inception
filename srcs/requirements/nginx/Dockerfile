FROM debian:bookworm

RUN apt-get update && apt-get install -y --no-install-recommends nginx

COPY conf/default.conf /etc/nginx/default.template
COPY conf/bonus.inc /etc/nginx/bonus.inc
COPY tools/entrypoint.sh /usr/local/bin/entrypoint.sh

ENTRYPOINT ["sh", "/usr/local/bin/entrypoint.sh"]
CMD ["nginx", "-g", "daemon off;"]
