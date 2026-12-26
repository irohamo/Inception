FROM debian:bookworm
RUN apt-get update && apt-get install -y --no-install-recommends python3
COPY monitor.py /srv/monitor.py
USER nobody
CMD ["python3", "/srv/monitor.py"]
