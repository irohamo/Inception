FROM debian:bookworm
RUN apt-get update && apt-get install -y --no-install-recommends redis-server
COPY start.sh /start.sh
CMD ["sh", "/start.sh"]
