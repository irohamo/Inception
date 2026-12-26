FROM debian:bookworm
RUN apt-get update && apt-get install -y --no-install-recommends nginx
COPY index.html /var/www/html/index.html
CMD ["nginx", "-g", "daemon off;"]
