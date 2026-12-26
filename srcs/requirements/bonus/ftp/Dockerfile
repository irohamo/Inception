FROM debian:bookworm
RUN apt-get update && apt-get install -y --no-install-recommends python3-pyftpdlib python3-openssl
COPY server.py /srv/server.py
CMD ["python3", "/srv/server.py"]
